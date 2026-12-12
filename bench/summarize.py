#!/usr/bin/env python3
"""The AWS tables and charts from the benchmark CSVs.

    python3 bench/summarize.py [results dir]        default: results/

Reads every <engine>.csv under the results dir (any depth: one directory per instance is fine), and writes
results/summary.csv, results/summary.md and the charts docs/img/aws-speedup(-dark).svg and
docs/img/aws-cost(-dark).svg.

Rules: a GPU arm is one whose name starts with gpu, tornado or jit; everything else is the engine's own CPU path.
Speed-up = the baseline's fastest run / the GPU's slowest run. Cost per run = on-demand price per hour x time.
Baselines: the engine's own CPU path on the same GPU instance, and on the Xeon 6 instance of similar price."""
import collections
import csv
import glob
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "results")
# eu-north-1 on-demand, December 2026
PRICE = {"g6e.4xlarge": 3.187, "g5.4xlarge": 1.722, "g6.4xlarge": 1.403, "m8id.8xlarge": 2.218,
         "g6e.8xlarge": 4.804, "g5.8xlarge": 2.904, "g6.8xlarge": 2.137}
GPU_NAME = {"g6e.4xlarge": "L40S", "g5.4xlarge": "A10G", "g6.4xlarge": "L4", "g6e.8xlarge": "L40S",
            "g5.8xlarge": "A10G", "g6.8xlarge": "L4"}
CPU_INSTANCE = "m8id.8xlarge"
ENGINE_TITLE = {"paimon": "Apache Paimon: primary-key compaction", "spark": "Apache Spark: a UDF RAPIDS declines",
                "flink": "Apache Flink: SQL risk scoring", "trino": "Trino: TPC-H over Iceberg",
                "iceberg": "Apache Iceberg: sorted compaction"}


def is_gpu(arm):
    return arm.split("/")[0].startswith(("gpu", "tornado", "jit"))


runs = collections.defaultdict(list)   # (engine, workload, instance, side) -> [seconds]
answers_ok = True
for f in glob.glob(os.path.join(SRC, "**", "*.csv"), recursive=True):
    if os.path.basename(f).startswith("summary"):
        continue
    for r in csv.DictReader(open(f)):
        if "engine" not in r or not r.get("seconds"):
            continue
        if r["answer"] in ("DIFFERS", "NO"):
            answers_ok = False
        side = "gpu" if is_gpu(r["arm"]) else ("rapids" if r["arm"].startswith("rapids") else "cpu")
        try:
            runs[(r["engine"], r["workload"], r["instance"], side)].append(float(r["seconds"]))
        except ValueError:
            pass

rows = []
for (engine, workload, inst, side), secs in sorted(runs.items()):
    if side != "gpu" or inst not in PRICE:
        continue
    gpu_slow = max(secs)
    same_cpu = runs.get((engine, workload, inst, "cpu"))
    iso = runs.get((engine, workload, CPU_INSTANCE, "cpu"))
    row = dict(engine=engine, workload=workload, instance=inst, gpu=GPU_NAME.get(inst, "?"),
               gpu_s=round(gpu_slow, 3), gpu_cents=round(gpu_slow * PRICE[inst] / 36, 3),
               same_host_cpu_s=round(min(same_cpu), 3) if same_cpu else "",
               speedup_same_host=round(min(same_cpu) / gpu_slow, 2) if same_cpu else "",
               xeon6_s=round(min(iso), 3) if iso else "",
               speedup_vs_xeon6=round(min(iso) / gpu_slow, 2) if iso else "",
               xeon6_cents=round(min(iso) * PRICE[CPU_INSTANCE] / 36, 3) if iso else "",
               cheaper_vs_xeon6=round((min(iso) * PRICE[CPU_INSTANCE]) / (gpu_slow * PRICE[inst]), 2) if iso else "")
    rows.append(row)

os.makedirs(os.path.join(ROOT, "results"), exist_ok=True)
if not rows:
    sys.exit(f"no GPU runs found under {SRC}")
with open(os.path.join(ROOT, "results", "summary.csv"), "w", newline="") as fh:
    w = csv.DictWriter(fh, fieldnames=list(rows[0]))
    w.writeheader()
    w.writerows(rows)
md = ["| Engine | Workload | GPU (instance) | GPU | Engine on the same host | Xeon 6 `m8id.8xlarge` | Faster vs Xeon 6 | Cheaper per run vs Xeon 6 |",
      "|---|---|---|---|---|---|---|---|"]
for r in rows:
    md.append(f"| {r['engine']} | {r['workload']} | {r['gpu']} (`{r['instance']}`) | {r['gpu_s']} s | "
              f"{r['same_host_cpu_s']} s ({r['speedup_same_host']}x) | {r['xeon6_s']} s | **{r['speedup_vs_xeon6']}x** | "
              f"**{r['cheaper_vs_xeon6']}x** ({r['gpu_cents']} vs {r['xeon6_cents']} cents) |")
md.append("")
md.append("All answers equal to the engine's own." if answers_ok else "**Some answers differ: see the CSVs.**")
open(os.path.join(ROOT, "results", "summary.md"), "w").write("\n".join(md) + "\n")
print("\n".join(md))

# charts: the best GPU per engine vs the Xeon 6 baseline (speed-up and cost ratio), light and dark
try:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    import matplotlib.ticker
except ImportError:
    sys.exit(0)
import statistics


def label(r):
    w = r["workload"]
    if r["engine"] == "iceberg":
        return "Apache Iceberg: CDC deletes to deletion vectors" if "eq-delete" in w else "Apache Iceberg: sorted compaction"
    return ENGINE_TITLE.get(r["engine"], r["engine"])


# per chart line (engine and kind of work) and GPU: the median over tables / queries / sizes; then the GPU with
# the best cost per run against the Xeon 6
groups = collections.defaultdict(list)
for r in rows:
    if r["speedup_vs_xeon6"] != "":
        groups[(label(r), r["instance"])].append(r)
med = {}
for (lab, inst), rs in groups.items():
    m = dict(gpu=rs[0]["gpu"], instance=inst,
             speedup_vs_xeon6=round(statistics.median(x["speedup_vs_xeon6"] for x in rs), 2),
             cheaper_vs_xeon6=round(statistics.median(x["cheaper_vs_xeon6"] for x in rs), 2))
    if lab not in med or m["cheaper_vs_xeon6"] > med[lab]["cheaper_vs_xeon6"]:
        med[lab] = m
best = med
THEMES = {"": dict(bg="#F7F9FC", text="#172033", muted="#4E5B70", bar="#F0B32A", bar2="#12946A", grid="#DCE4EE"),
          "-dark": dict(bg="#0B0A09", text="#F2EFE9", muted="#ABA397", bar="#E1B51B", bar2="#62E3B3", grid="#2C2721")}
for key, label, col in (("speedup_vs_xeon6", "times faster than the engine on a Xeon 6 instance of similar price", "bar"),
                        ("cheaper_vs_xeon6", "times cheaper per run (AWS on-demand prices)", "bar2")):
    for suffix, t in THEMES.items():
        names = [e + f"\none {best[e]['gpu']} ({best[e]['instance']}) vs Xeon 6 (m8id.8xlarge)" for e in best]
        vals = [best[e][key] for e in best]
        fig, ax = plt.subplots(figsize=(9, 0.7 + 0.75 * len(vals)), facecolor=t["bg"])
        ax.set_facecolor(t["bg"])
        logscale = max(vals) / max(min(vals), 0.1) > 15
        bars = ax.barh(names, [v - 0.5 if logscale else v for v in vals], color=t[col], height=0.55, left=0.5 if logscale else 0)
        ax.axvline(1, color=t["muted"], lw=1, ls="--")
        for b, v in zip(bars, vals):
            x = v * 1.08 if logscale else v + max(vals) * 0.01
            ax.text(x, b.get_y() + b.get_height() / 2, f"{v:g}x", va="center",
                    color=t["text"], fontsize=11, fontweight="bold")
        ax.invert_yaxis()
        fig.suptitle(label, color=t["text"], fontsize=12, x=0.02, ha="left")
        ax.tick_params(colors=t["text"], labelsize=10)
        for s in ax.spines.values():
            s.set_visible(False)
        ax.xaxis.grid(True, color=t["grid"])
        ax.set_axisbelow(True)
        if logscale:
            ax.set_xscale("log")
            ax.set_xlim(0.5, max(vals) * 2.2)
            ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"{v:g}x"))
        else:
            ax.set_xlim(0, max(vals) * 1.15)
        fig.tight_layout()
        name = "aws-speedup" if key.startswith("speed") else "aws-cost"
        fig.savefig(os.path.join(ROOT, "docs", "img", f"{name}{suffix}.svg"), facecolor=t["bg"])
        plt.close(fig)
print("charts written")
