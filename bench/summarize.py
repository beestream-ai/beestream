#!/usr/bin/env python3
"""The AWS tables and charts from the benchmark CSVs.

    python3 bench/summarize.py [results dir]        default: results/

Reads every <engine>.csv under the results dir (any depth: one directory per instance is fine), and writes
results/summary.csv, results/summary.md and the charts docs/img/aws-speedup(-dark).svg and
docs/img/aws-cost(-dark).svg.

Rules: a GPU arm is one whose name starts with gpu, tornado or jit; everything else is the engine's own CPU path.
Speed-up = the baseline's fastest run / the GPU's slowest run. Cost per run = on-demand price per hour x time.
Baselines: the engine's own CPU path on the same GPU instance, and the fastest run on a CPU-only instance (the
Xeon 6 m8id.8xlarge for the engine campaign; for JVector, the fastest of Zen 4, Graviton4 and Sapphire Rapids).
Cost reduction = 1 - GPU cost per run / CPU cost per run (negative: the GPU run cost more)."""
import collections
import csv
import glob
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "results")
# eu-north-1 on-demand, December 2026
PRICE = {"g6e.4xlarge": 3.187, "g5.4xlarge": 1.722, "g6.4xlarge": 1.403, "g6e.8xlarge": 4.804, "g5.8xlarge": 2.904,
         "g6.8xlarge": 2.137, "m8id.8xlarge": 2.218, "c7a.8xlarge": 1.758, "c8g.8xlarge": 1.362, "c7i.8xlarge": 1.529,
         "m7a.8xlarge": 1.971, "r8g.8xlarge": 2.005, "m7i.8xlarge": 1.714,
         # us-east-1 on-demand (the 8-vCPU GPU sizes run there; quota of one 8-vCPU GPU host)
         "g6.2xlarge": 0.978, "g5.2xlarge": 1.212, "g6e.2xlarge": 2.242}
GPU_NAME = {"g6e.4xlarge": "L40S", "g5.4xlarge": "A10G", "g6.4xlarge": "L4", "g6e.8xlarge": "L40S",
            "g5.8xlarge": "A10G", "g6.8xlarge": "L4", "g6.2xlarge": "L4", "g5.2xlarge": "A10G", "g6e.2xlarge": "L40S"}
CPU_NAME = {"m8id.8xlarge": "Xeon 6", "c7a.8xlarge": "AMD Zen 4", "c8g.8xlarge": "Graviton4",
            "c7i.8xlarge": "Sapphire Rapids", "m7a.8xlarge": "AMD Zen 4", "r8g.8xlarge": "Graviton4",
            "m7i.8xlarge": "Sapphire Rapids"}
ENGINE_TITLE = {"paimon": "Apache Paimon: primary-key compaction", "spark": "Apache Spark: a UDF RAPIDS declines",
                "flink": "Apache Flink: nearest-depot SQL", "trino": "Trino: TPC-H over Iceberg",
                "jitsql": "jitSQL: TPC-H, a SQL engine on the GPU",
                "iceberg": "Apache Iceberg: sorted compaction", "jvector": "JVector: vector index builds"}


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
    gpu_cost = gpu_slow * PRICE[inst] / 3600
    same_cpu = runs.get((engine, workload, inst, "cpu"))
    # the CPU baseline: the fastest run of this workload on any CPU-only instance
    cands = [(min(v), i) for (e, w, i, sd), v in runs.items()
             if e == engine and w == workload and sd == "cpu" and i not in GPU_NAME and i in PRICE]
    base_s, base_i = min(cands) if cands else (None, None)
    base_cost = base_s * PRICE[base_i] / 3600 if base_s else None
    rows.append(dict(
        engine=engine, workload=workload, instance=inst, gpu=GPU_NAME.get(inst, "?"),
        gpu_s=round(gpu_slow, 3), gpu_usd=round(gpu_cost, 5),
        same_host_cpu_s=round(min(same_cpu), 3) if same_cpu else "",
        speedup_same_host=round(min(same_cpu) / gpu_slow, 2) if same_cpu else "",
        cpu_instance=base_i or "", cpu=CPU_NAME.get(base_i, "") if base_i else "",
        cpu_s=round(base_s, 3) if base_s else "", cpu_usd=round(base_cost, 5) if base_cost else "",
        speedup_vs_cpu=round(base_s / gpu_slow, 2) if base_s else "",
        cheaper_vs_cpu=round(base_cost / gpu_cost, 2) if base_cost else "",
        cost_reduction_pct=round((1 - gpu_cost / base_cost) * 100) if base_cost else ""))

os.makedirs(os.path.join(ROOT, "results"), exist_ok=True)
if not rows:
    sys.exit(f"no GPU runs found under {SRC}")
with open(os.path.join(ROOT, "results", "summary.csv"), "w", newline="") as fh:
    w = csv.DictWriter(fh, fieldnames=list(rows[0]))
    w.writeheader()
    w.writerows(rows)


def money(usd):
    return f"{usd * 100:.2f} ¢" if usd < 1 else f"${usd:.2f}"


md = ["| Engine | Workload | GPU (instance) | GPU time | CPU baseline (instance) | CPU time | Faster | Cost per run, GPU vs CPU | Cost reduction |",
      "|---|---|---|---|---|---|---|---|---|"]
for r in rows:
    if r["cpu_s"] == "":
        continue
    md.append(f"| {r['engine']} | {r['workload']} | {r['gpu']} (`{r['instance']}`) | {r['gpu_s']} s | "
              f"{r['cpu']} (`{r['cpu_instance']}`) | {r['cpu_s']} s | **{r['speedup_vs_cpu']}x** | "
              f"{money(r['gpu_usd'])} vs {money(r['cpu_usd'])} | **{r['cost_reduction_pct']}%** |")
md.append("")
md.append("Cost per run = on-demand price x time. A negative cost reduction means the GPU instance cost more for that "
          "run. " + ("All answers equal to the engine's own." if answers_ok else "**Some answers differ: see the CSVs.**"))
open(os.path.join(ROOT, "results", "summary.md"), "w").write("\n".join(md) + "\n")
print("\n".join(md))

# charts: per engine and kind of work, the best GPU vs its CPU baseline (speed-up and cost reduction), light and dark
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
    if r["engine"] == "jitsql":
        return "jitSQL: TPC-H, tables in memory" if "in-memory" in w else "jitSQL: TPC-H from Parquet"
    return ENGINE_TITLE.get(r["engine"], r["engine"])


# per chart line (engine and kind of work) and GPU: the median over tables / queries / sizes; then the GPU with
# the best cost per run against the CPU baseline
groups = collections.defaultdict(list)
for r in rows:
    if r["speedup_vs_cpu"] != "":
        groups[(label(r), r["instance"])].append(r)
med = {}
for (lab, inst), rs in groups.items():
    m = dict(gpu=rs[0]["gpu"], instance=inst,
             speedup_vs_xeon6=round(statistics.median(x["speedup_vs_cpu"] for x in rs), 2),
             cpu=rs[0]["cpu"], cpu_instance=rs[0]["cpu_instance"],
             cost_reduction_pct=round(statistics.median(x["cost_reduction_pct"] for x in rs)),
             cheaper_vs_xeon6=round(statistics.median(x["cheaper_vs_cpu"] for x in rs), 2))
    if lab not in med or m["cost_reduction_pct"] > med[lab]["cost_reduction_pct"]:
        med[lab] = m
best = med
THEMES = {"": dict(bg="#F7F9FC", text="#172033", muted="#4E5B70", bar="#F0B32A", bar2="#12946A", grid="#DCE4EE"),
          "-dark": dict(bg="#0B0A09", text="#F2EFE9", muted="#ABA397", bar="#E1B51B", bar2="#62E3B3", grid="#2C2721")}
for key, label, col in (("speedup_vs_xeon6", "times faster than the engine on a CPU instance (median per workload)", "bar"),
                        ("cost_reduction_pct", "% lower cost per run than the CPU instance (AWS on-demand prices)", "bar2")):
    for suffix, t in THEMES.items():
        names = [e + f"\none {best[e]['gpu']} ({best[e]['instance']}) vs {best[e]['cpu']} ({best[e]['cpu_instance']})" for e in best]
        vals = [best[e][key] for e in best]
        fig, ax = plt.subplots(figsize=(9, 0.7 + 0.75 * len(vals)), facecolor=t["bg"])
        ax.set_facecolor(t["bg"])
        logscale = key.startswith("speed") and max(vals) / max(min(vals), 0.1) > 15
        bars = ax.barh(names, [v - 0.5 if logscale else v for v in vals], color=t[col], height=0.55, left=0.5 if logscale else 0)
        ax.axvline(1 if key.startswith("speed") else 0, color=t["muted"], lw=1, ls="--")
        for b, v in zip(bars, vals):
            x = v * 1.08 if logscale else v + max(vals) * 0.01
            ax.text(x, b.get_y() + b.get_height() / 2, f"{v:g}x" if key.startswith("speed") else (f"{v:g}% lower" if v >= 0 else f"{-v:g}% higher"), va="center",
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
            ax.set_xlim(min(0, min(vals) * 1.3), max(vals) * 1.3)
        fig.tight_layout()
        name = "aws-speedup" if key.startswith("speed") else "aws-cost"
        fig.savefig(os.path.join(ROOT, "docs", "img", f"{name}{suffix}.svg"), facecolor=t["bg"])
        plt.close(fig)
print("charts written")
