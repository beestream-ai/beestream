#!/usr/bin/env python3
"""JVector's AWS results (jitJVector: GPU graph builds vs JVector main on the fastest of three CPU architectures,
eu-north-1, November-December 2026) as results/jvector/<instance>/jvector.csv in this repo's format.

Source: the jitJVector README results table and its benchmark report (section 4.3 for the 1B shard totals,
section 4.7 for JVector main). One row per benchmark and side: the GPU build (L40S) and the fastest CPU on main."""
import csv
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# benchmark, GPU instance, GPU seconds, fastest CPU instance (JVector main), CPU seconds
ROWS = [
    ("cohere-1m-1024d", "g6e.4xlarge", 11.4, "c7a.8xlarge", 49.50),
    ("ada002-1m-1536d", "g6e.4xlarge", 13.5, "c7a.8xlarge", 70.56),
    ("sift-1m-128d", "g6e.4xlarge", 8.6, "c8g.8xlarge", 17.33),
    ("cohere-10m-1024d", "g6e.8xlarge", 151.0, "m7a.8xlarge", 530.16),
    ("deep-1b-96d-50shards", "g6e.4xlarge", 7676.0, "c8g.8xlarge", 8.72 * 3600),
    ("bigann-1b-128d-50shards", "g6e.4xlarge", 12875.0, "c8g.8xlarge", 9.78 * 3600),
    ("text2image-1b-200d-50shards", "g6e.8xlarge", 10915.0, "c8g.8xlarge", 8.94 * 3600),
]
by_inst = {}
for bench, gi, gs, ci, cs in ROWS:
    by_inst.setdefault(gi, []).append(["jvector", f"graph-build-{bench}", "gpu-cuvs-tornadovm", 1, f"{gs:.1f}",
                                       "same-recall", "NVIDIA L40S", gi, "2026-12-01"])
    by_inst.setdefault(ci, []).append(["jvector", f"graph-build-{bench}", "cpu-jvector-main", 1, f"{cs:.1f}",
                                       "same-recall", "none", ci, "2026-12-01"])
for inst, rows in by_inst.items():
    d = os.path.join(ROOT, "results", "jvector", inst)
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "jvector.csv"), "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["engine", "workload", "arm", "run", "seconds", "answer", "gpu", "instance", "date"])
        w.writerows(rows)
    print(d)
