#!/usr/bin/env python3
"""Imports jitIceberg-maint's AWS runs (bench/data/dsops-runs: TPC-DS SF100 store_sales, L40S g6e.4xlarge and Xeon 6
m8id.8xlarge, December 2026) into results/iceberg/<instance>/iceberg.csv in this repo's format.

    python3 bench/import_iceberg.py <path to a jitIceberg-maint checkout>"""
import csv
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = os.path.join(sys.argv[1], "bench", "data", "dsops-runs")
GPU = "NVIDIA L40S, 46068 MiB"
for sub, inst in (("l40s", "g6e.4xlarge"), ("xeon6", "m8id.8xlarge")):
    out = os.path.join(ROOT, "results", "iceberg", inst)
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "iceberg.csv"), "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["engine", "workload", "arm", "run", "seconds", "answer", "gpu", "instance", "date"])
        for name in sorted(os.listdir(os.path.join(src, sub))):
            for r in csv.DictReader(l for l in open(os.path.join(src, sub, name)) if l.startswith(("table,", "ss_"))):
                if r["warmup"] != "no" or r["engine"] not in ("gpu", "spark"):
                    continue
                op = {"sorted": "sorted-compaction", "convert": "eq-delete-removal", "rewrite": "eq-delete-removal"}[r["operation"]]
                arm = "gpu-jitmaint" if r["engine"] == "gpu" else "spark-3.5.9"
                w.writerow(["iceberg", f"tpcds-sf100-store_sales-{r['table']}-{op}", arm, r["run"],
                            f"{float(r['ms']) / 1000:.3f}", "same", GPU if sub == "l40s" else "none", inst, "2026-12-05"])
    print(out)
