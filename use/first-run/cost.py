#!/usr/bin/env python3
"""Read checked-in answer-matched Spark or Iceberg CSVs and explore compute cost."""
import argparse
import csv
import math
from pathlib import Path

RESULTS = Path(__file__).resolve().parents[2] / "results"
CPU = "m8id.8xlarge"
# Historical comparison inputs from bench/summarize.py, USD per instance hour.
RATES = {CPU: 2.218, "g6e.4xlarge": 3.187, "g6.2xlarge": 0.978}
LAYOUTS = {"position": "pos", "vector": "dv", "equality": "eq"}


def samples(directory, engine, instance, workload, arm, expected):
    path = directory / engine / instance / (engine + ".csv")
    with path.open(newline="", encoding="utf-8") as stream:
        rows = [
            row
            for row in csv.DictReader(stream)
            if row["workload"] == workload and row["arm"] == arm
        ]
    if len(rows) != expected or len({r["run"] for r in rows}) != expected:
        raise ValueError(f"{path}: expected {expected} distinct {arm} runs of {workload}")
    times = []
    for row in rows:
        if (row["answer"], row["engine"], row["instance"]) != ("same", engine, instance):
            raise ValueError(f"{path}: unexpected result in run {row['run']}")
        seconds = float(row["seconds"])
        if not math.isfinite(seconds) or seconds <= 0:
            raise ValueError(f"{path}: invalid time in run {row['run']}")
        times.append(seconds)
    return times


def comparison(case, directory=RESULTS):
    if case == "spark":
        engine, gpu = "spark", "g6.2xlarge"
        work = "movielens-25m-9998000pairs"
        cpu_arm, gpu_arm, runs = "cpu/CPU", "tornado/TORNADOVM_KERNEL", 3
    else:
        engine, gpu = "iceberg", "g6e.4xlarge"
        work = f"tpcds-sf100-store_sales-ss_{LAYOUTS[case]}-sorted-compaction"
        cpu_arm, gpu_arm, runs = "spark-3.5.9", "gpu-jitmaint", 2
    cpu_times = samples(directory, engine, CPU, work, cpu_arm, runs)
    gpu_times = samples(directory, engine, gpu, work, gpu_arm, runs)
    return gpu, min(cpu_times), max(gpu_times)


def estimate(cpu_s, gpu_s, cpu_rate, gpu_rate, extra_gpu_s=0):
    """Compare matched runs, allowing extra GPU time for setup or idle allocation."""
    if not all(math.isfinite(x) and x > 0 for x in (cpu_s, gpu_s, cpu_rate, gpu_rate)):
        raise ValueError("Use positive finite times and hourly rates")
    if not math.isfinite(extra_gpu_s) or extra_gpu_s < 0:
        raise ValueError("Extra GPU time must be finite and nonnegative")
    cpu = cpu_s * cpu_rate / 3600
    gpu = (gpu_s + extra_gpu_s) * gpu_rate / 3600
    return cpu, gpu, 100 * (gpu / cpu - 1), cpu_s * cpu_rate / gpu_rate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("case", choices=["spark", *LAYOUTS], help="Spark or Iceberg delete layout")
    parser.add_argument("--cpu-hour", type=float, default=RATES[CPU], help="USD per CPU host-hour")
    parser.add_argument("--gpu-hour", type=float, help="USD per GPU host-hour")
    parser.add_argument("--extra-gpu-seconds", type=float, default=0, help="extra billed time per GPU job")
    args = parser.parse_args()
    try:
        host, cpu_s, gpu_s = comparison(args.case)
        rate = RATES[host] if args.gpu_hour is None else args.gpu_hour
        cpu, gpu, change, limit = estimate(cpu_s, gpu_s, args.cpu_hour, rate, args.extra_gpu_seconds)
    except (OSError, ValueError, KeyError) as exc:
        parser.error(str(exc))
    print(f"CPU  {CPU}  {cpu_s:.3f} s at ${args.cpu_hour:.3f}/h = ${cpu:.5f} per run")
    print(f"GPU  {host}  {gpu_s:.3f} s + {args.extra_gpu_seconds:g} s at ${rate:.3f}/h = ${gpu:.5f} per run")
    print(f"GPU compute cost change {change:+.1f}%   GPU break-even time {limit:.3f} s total")
    print("Historical timings. Compute time only. No storage, network or minimum billing.")


if __name__ == "__main__":
    main()
