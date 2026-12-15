#!/usr/bin/env bash
# jitSQL in one command: TPC-H (DuckDB's dbgen, Parquet with exact DECIMAL prices), DuckDB's answers to the 22
# queries as the key, then all 22 queries through jitSQL in each mode, every answer checked against DuckDB's.
#   GPU instance: resident (tables on the GPU), streamed (host decode, overlapped copies) and device (libcudf
#                 decode on the GPU), plus jitSQL's CPU modes and DuckDB on the same host
#   CPU instance (BEESTREAM_CPU_ONLY=1): jitSQL's CPU modes (from files, resident) and DuckDB
#   demo    SF1, 3 runs     bench   SF10 (SF=...), 5 runs; each after warm-up runs
set -euo pipefail
MODE=${1:-demo}
source /opt/beestream/common.sh
case "$MODE" in
  demo)  SF=1; RUNS=3 ;;
  bench) SF=${SF:-10}; RUNS=${RUNS:-5} ;;
  shell) exec bash ;;
  *) echo "usage: $0 demo|bench|shell"; usage_common; exit 1 ;;
esac
say "jitSQL $MODE on $(gpu_info)"
# device mode loads libcudf (the release TornadoVM 8.2.0's cuDF library links), shipped in the base image
export LD_LIBRARY_PATH=$(cat "$CUDF_LD_FILE"):/usr/local/cuda/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
MEM_GB=$(awk '/MemTotal/ {print int($2 / 1048576)}' /proc/meminfo)
HEAP=${HEAP:-$(( MEM_GB * 60 / 100 ))g}
W=${WORK:-/work}; DATA=$W/tpch/sf$SF; RES=$W/jitsql-res; rm -rf "$RES"; mkdir -p "$RES"
QS=$(seq -s, 1 22)
if [ ! -f "$DATA/_SPEC" ]; then
  say "TPC-H SF$SF to Parquet (DuckDB dbgen)"
  python3 "$JITSQL/spike/scripts/gen_tpch.py" --sf "$SF" --out "$DATA" --mem "$(( MEM_GB * 70 / 100 ))GB" | tail -2
fi
say "DuckDB: answers and timings, 22 queries, $(nproc) threads"
python3 "$JITSQL/spike/scripts/run_duckdb.py" --sf "$SF" --data "$DATA" --res "$RES" --queries "$(seq -s ' ' 1 22)" \
  --runs "$RUNS" --threads "$(nproc)" | tail -3
CP="$JITSQL/jitsql-bench/target/jitsql-bench-0.1.0-SNAPSHOT.jar:$JITSQL/jitsql-bench/target/lib/*"
bench() {   # bench MODE ARM WARMUP DATA ANSWERS [java options...]: one JVM per query, as jitSQL's core-check.sh runs
  local m=$1 arm=$2 w=$3 data=$4 answers=$5 q failed=""; shift 5
  say "jitSQL $m ($arm)"
  for q in $(seq 1 22); do
    "$JAVA_HOME/bin/java" "$@" -Xmx"$HEAP" --add-modules jdk.incubator.vector -cp "$CP" ai.beestream.jitsql.bench.Bench \
      --query "$q" --sf "$SF" --data "$data" --answers "$answers" --mode "$m" --warmup "$w" --runs "$RUNS" \
      --threads "$(nproc)" --out "$RES/$arm.jsonl" >> "$RES/$arm.log" 2>&1 || failed="$failed q$q"
  done
  [ -n "$failed" ] && say "$arm: jitSQL exited non-zero on$failed (see $arm.log)"
  grep -cE '"check":"match' "$RES/$arm.jsonl" 2>/dev/null | sed "s/^/  runs matching DuckDB: /" || true
}
if [ "$CPU_ONLY" != 1 ]; then
  DEVMEM=${DEVMEM:-$(( $(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits | head -1) * 80 / 100 / 1024 ))GB}
  TVM=(@"$TORNADO_SDK/tornado-argfile" -Dtornado.device.memory="$DEVMEM")
  bench resident gpu-resident 2 "$DATA" "$RES/answers/sf$SF" "${TVM[@]}"
  bench streamed gpu-streamed 6 "$DATA" "$RES/answers/sf$SF" "${TVM[@]}"
  # Device mode (libcudf decode) reads decimals stored as DOUBLE only (jitSQL README, Limits): a DOUBLE copy of the
  # same data, with DuckDB's answers on that copy, recorded as its own workload (tpch-sfN-double)
  DDATA=$W/tpch/sf$SF-double; DRES=$RES/double; mkdir -p "$DRES"
  if [ ! -f "$DDATA/_SPEC" ]; then
    say "TPC-H SF$SF to Parquet with DOUBLE prices, for device mode"
    python3 "$JITSQL/spike/scripts/gen_tpch.py" --sf "$SF" --double --out "$DDATA" --mem "$(( MEM_GB * 70 / 100 ))GB" | tail -1
  fi
  python3 "$JITSQL/spike/scripts/run_duckdb.py" --sf "$SF" --data "$DDATA" --res "$DRES" --queries "$(seq -s ' ' 1 22)" \
    --runs 1 --threads "$(nproc)" > /dev/null
  bench device gpu-device-double 6 "$DDATA" "$DRES/answers/sf$SF" "${TVM[@]}"
  rm -rf "$DDATA"
fi
# The CPU modes need TornadoVM's API classes (provided scope in jitSQL's build) but no device and no argfile
API=$(ls "$TORNADO_SDK"/share/java/tornado/tornado-api-*.jar | head -1)
CP="$CP:$API"
bench cpu cpu-jitsql-files 6 "$DATA" "$RES/answers/sf$SF"
bench cpu_resident cpu-jitsql-resident 2 "$DATA" "$RES/answers/sf$SF"
cp "$RES"/*.jsonl "$RES"/*.log "$BEESTREAM_RESULTS/" 2>/dev/null || true
rc=0
python3 - "$RES" "$BEESTREAM_RESULTS/jitsql.csv" "$SF" "$(gpu_info)" "$(instance)" <<'EOF' || rc=$?
import csv, glob, json, os, statistics, sys, datetime
res, dst, sf, gpu, inst = sys.argv[1:6]
now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
rows, bad, medians = [], 0, {}


def workload(arm):
    # each GPU mode is compared with the CPU arms that start from the same place:
    #   in memory:     GPU resident against jitSQL's CPU resident mode
    #   from Parquet:  GPU streamed (host decode) against jitSQL's CPU from files and DuckDB
    #   DOUBLE Parquet: GPU device mode (libcudf decode), which reads decimals stored as DOUBLE only
    if arm.endswith("-double"):
        return f"tpch-sf{sf}-double-parquet"
    if arm.endswith("resident"):
        return f"tpch-sf{sf}-in-memory"
    return f"tpch-sf{sf}-parquet"


for f in sorted(glob.glob(os.path.join(res, "*.jsonl"))):
    arm = os.path.basename(f)[:-6]
    for line in open(f):
        r = json.loads(line)
        if r.get("warmup"):
            continue
        q = int(r["query"]); ms = float(r["ms"])
        if arm == "duckdb":
            answer = "reference"
        else:
            answer = "same" if str(r.get("check", "")).startswith("match") else "DIFFERS"
            bad += answer != "same"
        wl = workload(arm)
        rows.append(["jitsql", f"{wl}-q{q:02d}", arm, r["run"], f"{ms / 1000:.4f}", answer, gpu, inst, now])
        medians.setdefault(arm, {}).setdefault(q, []).append(ms)
for arm, qs in medians.items():
    if len(qs) == 22:
        total = sum(statistics.median(v) for v in qs.values()) / 1000
        wl = workload(arm)
        rows.append(["jitsql", f"{wl}-all22", arm, 1, f"{total:.3f}", "same" if arm == "duckdb" else "sum-of-medians", gpu, inst, now])
        print(f"  {arm:22s} all 22: {total:8.3f} s (sum of medians)")
    else:
        print(f"  {arm:22s} {len(qs)} of 22 queries ran")
fresh = not os.path.exists(dst)
with open(dst, "a", newline="") as fh:
    w = csv.writer(fh)
    if fresh:
        w.writerow(["engine", "workload", "arm", "run", "seconds", "answer", "gpu", "instance", "date"])
    w.writerows(rows)
sys.exit(1 if bad else 0)
EOF
if [ $rc = 0 ]; then say "same answers: yes (every jitSQL run matched DuckDB's)"; else say "same answers: NO (see the CSV)"; exit 1; fi
echo "CSV: $BEESTREAM_RESULTS/jitsql.csv"
