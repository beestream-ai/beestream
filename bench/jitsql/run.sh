#!/usr/bin/env bash
# jitSQL in one command, against DuckDB, Apache Spark and Spark with the RAPIDS Accelerator, on TPC-H's 22 queries.
# Per scale factor: TPC-H by DuckDB's dbgen into Parquet (exact DECIMAL prices); DuckDB answers the 22 queries (the key
# every other engine is checked against) and is timed; then, every answer checked against DuckDB's:
#   GPU instance: jitSQL resident (tables on the GPU), streamed (host decode) and device (libcudf decode, DOUBLE copy);
#                 Spark with the RAPIDS Accelerator; plus every CPU arm below on the same host
#   every instance: jitSQL's CPU modes (from files, resident), Spark on the CPU, DuckDB
#   demo    SF1, 3 runs     bench   SCALES (default "10"; SF100 only on hosts with 100 GB of memory or more)
# Spark runs DuckDB's own query texts (export_queries.py), so all engines run the same SQL.
set -euo pipefail
MODE=${1:-demo}
source /opt/beestream/common.sh
case "$MODE" in
  demo)  SCALES=1; RUNS=3 ;;
  bench) SCALES=${SCALES:-10}; RUNS=${RUNS:-5} ;;
  shell) exec bash ;;
  *) echo "usage: $0 demo|bench|shell"; usage_common; exit 1 ;;
esac
say "jitSQL $MODE on $(gpu_info), scales: $SCALES"
# device mode loads libcudf (the release TornadoVM 8.2.0's cuDF library links), shipped in the base image
export LD_LIBRARY_PATH=$(cat "$CUDF_LD_FILE"):/usr/local/cuda/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
MEM_GB=$(awk '/MemTotal/ {print int($2 / 1048576)}' /proc/meminfo)
HEAP=${HEAP:-$(( MEM_GB * 60 / 100 ))g}
W=${WORK:-/work}
CP0="$JITSQL/jitsql-bench/target/jitsql-bench-0.1.0-SNAPSHOT.jar:$JITSQL/jitsql-bench/target/lib/*"
# The CPU modes need TornadoVM's API classes (provided scope in jitSQL's build) but no device and no argfile
API=$(ls "$TORNADO_SDK"/share/java/tornado/tornado-api-*.jar | head -1)
QDIR=$W/tpch-queries; [ -d "$QDIR" ] || python3 /opt/beestream/export_queries.py "$QDIR" > /dev/null
# Spark: pyspark from PyPI (importable as is), or a Spark distribution in SPARK_HOME
SPARK_PY=""; [ -d "${SPARK_HOME:-/nonexistent}/python/lib" ] && SPARK_PY="$SPARK_HOME/python:$(ls "$SPARK_HOME"/python/lib/py4j-*.zip)"
rc_all=0

bench() {   # bench MODE ARM WARMUP DATA ANSWERS [java options...]: one JVM per query, as jitSQL's core-check.sh runs
  local m=$1 arm=$2 w=$3 data=$4 answers=$5 q failed=""; shift 5
  say "jitSQL $m ($arm), SF$SF"
  for q in $(seq 1 22); do
    "$JAVA_HOME/bin/java" "$@" -Xmx"$HEAP" --add-modules jdk.incubator.vector -cp "$CP" ai.beestream.jitsql.bench.Bench \
      --query "$q" --sf "$SF" --data "$data" --answers "$answers" --mode "$m" --warmup "$w" --runs "$RUNS" \
      --threads "$(nproc)" --out "$RES/$arm.jsonl" >> "$RES/$arm.log" 2>&1 || failed="$failed q$q"
  done
  [ -n "$failed" ] && say "$arm: jitSQL exited non-zero on$failed (see $arm.log)"
  grep -cE '"check":"match' "$RES/$arm.jsonl" 2>/dev/null | sed "s/^/  runs matching DuckDB: /" || true
}

spark() {   # spark ARM [--rapids]: Spark 4.0 in local mode, on JDK 21, over the same files
  local arm=$1; shift
  say "Spark ($arm), SF$SF"
  local jars=""; [ "${1:-}" = --rapids ] && jars="--jars $RAPIDS_JAR"
  JAVA_HOME=$JAVA21_HOME PYTHONPATH="$SPARK_PY" PYSPARK_SUBMIT_ARGS="$jars pyspark-shell" \
    python3 /opt/beestream/spark_tpch.py --data "$DATA" --answers "$RES/answers/sf$SF" --queries "$QDIR" \
      --out "$RES/$arm.jsonl" --sf "$SF" --warmup 1 --runs "$SPARK_RUNS" --memory "$(( MEM_GB * 60 / 100 ))g" "$@" \
      > "$RES/$arm.log" 2>&1 || say "$arm: Spark exited $? (see $arm.log)"
  grep -cE '"check": "match' "$RES/$arm.jsonl" 2>/dev/null | sed "s/^/  runs matching DuckDB: /" || true
}

for SF in $SCALES; do
  if [ "$SF" -ge 100 ] && [ "$MEM_GB" -lt "${SF100_MIN_GB:-100}" ]; then say "SF$SF skipped: needs a host with ${SF100_MIN_GB:-100} GB or more ($MEM_GB GB here)"; continue; fi
  DATA=$W/tpch/sf$SF; RES=$W/jitsql-res/sf$SF; rm -rf "$RES"; mkdir -p "$RES"; CP=$CP0
  if [ "$SF" -ge 100 ]; then STREAM_WARM=3; SPARK_RUNS=2; RUNS=${RUNS_SF100:-3}; else STREAM_WARM=6; SPARK_RUNS=$RUNS; fi
  if [ ! -f "$DATA/_SPEC" ]; then
    say "TPC-H SF$SF to Parquet (DuckDB dbgen)"
    python3 "$JITSQL/spike/scripts/gen_tpch.py" --sf "$SF" --out "$DATA" --mem "$(( MEM_GB * 70 / 100 ))GB" | tail -2
  fi
  say "DuckDB: answers and timings, 22 queries, $(nproc) threads, SF$SF"
  python3 "$JITSQL/spike/scripts/run_duckdb.py" --sf "$SF" --data "$DATA" --res "$RES" --queries "$(seq -s ' ' 1 22)" \
    --runs "$RUNS" --threads "$(nproc)" | tail -3
  if [ "$CPU_ONLY" != 1 ]; then
    DEVMEM=${DEVMEM:-$(( $(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits | head -1) * 80 / 100 / 1024 ))GB}
    TVM=(@"$TORNADO_SDK/tornado-argfile" -Dtornado.device.memory="$DEVMEM")
    bench resident gpu-resident 2 "$DATA" "$RES/answers/sf$SF" "${TVM[@]}"
    bench streamed gpu-streamed "$STREAM_WARM" "$DATA" "$RES/answers/sf$SF" "${TVM[@]}"
    # Device mode (libcudf decode) reads decimals stored as DOUBLE only (jitSQL README, Limits): a DOUBLE copy of the
    # same data, with DuckDB's answers on that copy, recorded as its own workload (tpch-sfN-double-parquet)
    DDATA=$W/tpch/sf$SF-double; DRES=$RES/double; mkdir -p "$DRES"
    if [ ! -f "$DDATA/_SPEC" ]; then
      say "TPC-H SF$SF to Parquet with DOUBLE prices, for device mode"
      python3 "$JITSQL/spike/scripts/gen_tpch.py" --sf "$SF" --double --out "$DDATA" --mem "$(( MEM_GB * 70 / 100 ))GB" | tail -1
    fi
    python3 "$JITSQL/spike/scripts/run_duckdb.py" --sf "$SF" --data "$DDATA" --res "$DRES" --queries "$(seq -s ' ' 1 22)" \
      --runs 1 --threads "$(nproc)" > /dev/null
    bench device gpu-device-double "$STREAM_WARM" "$DDATA" "$DRES/answers/sf$SF" "${TVM[@]}"
    spark rapids-spark --rapids
  fi
  CP="$CP0:$API"
  bench cpu cpu-jitsql-files "$STREAM_WARM" "$DATA" "$RES/answers/sf$SF"
  bench cpu_resident cpu-jitsql-resident 2 "$DATA" "$RES/answers/sf$SF"
  spark spark-cpu
  mkdir -p "$BEESTREAM_RESULTS/sf$SF"
  cp "$RES"/*.jsonl "$RES"/*.log "$BEESTREAM_RESULTS/sf$SF/" 2>/dev/null || true
  rc=0
  python3 - "$RES" "$BEESTREAM_RESULTS/jitsql.csv" "$SF" "$(gpu_info)" "$(instance)" <<'EOF' || rc=$?
import csv, glob, json, os, statistics, sys, datetime
res, dst, sf, gpu, inst = sys.argv[1:6]
now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
rows, bad, medians = [], 0, {}


def workload(arm):
    # each GPU mode is compared with the CPU arms that start from the same place:
    #   in memory:      GPU resident against jitSQL's CPU resident mode
    #   from Parquet:   GPU streamed, Spark with RAPIDS, against jitSQL's CPU from files, Spark on the CPU and DuckDB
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
        chk = str(r.get("check", ""))
        if arm == "duckdb":
            answer = "reference"
        elif chk.startswith("ERROR"):
            answer = "ERROR"          # the engine could not run the query: recorded, not timed
        else:
            answer = "same" if chk.startswith("match") else "DIFFERS"
            bad += answer != "same"
        if answer == "ERROR":
            continue
        wl = workload(arm)
        rows.append(["jitsql", f"{wl}-q{q:02d}", arm, r["run"], f"{ms / 1000:.4f}", answer, gpu, inst, now])
        medians.setdefault(arm, {}).setdefault(q, []).append(ms)
for arm, qs in medians.items():
    if len(qs) == 22:
        total = sum(statistics.median(v) for v in qs.values()) / 1000
        wl = workload(arm)
        rows.append(["jitsql", f"{wl}-all22", arm, 1, f"{total:.3f}", "same" if arm == "duckdb" else "sum-of-medians", gpu, inst, now])
        print(f"  {arm:22s} all 22: {total:9.3f} s (sum of medians)")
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
  if [ $rc = 0 ]; then say "SF$SF same answers: yes (every run matched DuckDB's)"; else say "SF$SF same answers: NO (see the CSV)"; rc_all=1; fi
done
echo "CSV: $BEESTREAM_RESULTS/jitsql.csv"
exit $rc_all
