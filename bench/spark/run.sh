#!/usr/bin/env bash
# spark-jitudf in one command.
#   demo    the project's integration test: UDFs RAPIDS declines, compiled and run on the GPU, every result
#           compared with Spark's own (27 checks, a few minutes)
#   bench   MovieLens 25M Tag Genome similarity (a cosine UDF over 1,128-wide vectors, ranked top-K per movie),
#           three arms: CPU Spark, RAPIDS with the UDF on its CPU fallback, RAPIDS with the UDF on the GPU;
#           1 warm-up + 3 runs each, rankings compared across arms
set -euo pipefail
source /opt/beestream/common.sh
MODE=${1:-demo}
cd "$ROOT"
export TORNADO_SDK=$TORNADOVM_HOME JAVA_HOME=$JAVA21_HOME
case "$MODE" in
  demo)
    say "spark-jitudf integration test on $(gpu_info)"
    ./scripts/run-spark.sh ai.beestream.jitudf.bench.IntegrationTest 2>&1 | tee /tmp/it.log | grep -E "CHECK|FAIL|PASS|CHECKS" | tail -40
    if grep -qE "CHECKS: [0-9]+, FAILURES: 0" /tmp/it.log; then say "same answers: yes ($(grep -oE 'CHECKS: [0-9]+' /tmp/it.log | tail -1))"
    else say "same answers: NO"; tail -30 /tmp/it.log; exit 1; fi ;;
  bench)   # SEEDS x POOL movies scored over the full Tag Genome (1,128 dims); default ~10M pairs
    say "MovieLens 25M similarity on $(gpu_info)"
    D=${WORK:-/work}/movielens; mkdir -p "$D"
    if [ ! -d "$D/ml-prepared" ]; then
      if [ ! -d "$D/ml-25m" ]; then
        URL=https://files.grouplens.org/datasets/movielens/ml-25m.zip
        # files.grouplens.org omits its intermediate certificate, which some CA bundles cannot complete; the file
        # is checked against its SHA-256 (taken over a verified download, 2026-12-12) whichever way it arrives
        SHA=8b21cfb7eb1706b4ec0aac894368d90acf26ebdfb6aced3ebd4ad5bd1eb9c6aa
        curl -fsSL -o "$D/ml-25m.zip" "$URL" 2>/dev/null || curl -fsSL --insecure -o "$D/ml-25m.zip" "$URL"
        echo "$SHA  $D/ml-25m.zip" | sha256sum -c --quiet || { say "MovieLens download: checksum mismatch"; exit 1; }
        (cd "$D" && python3 -m zipfile -e ml-25m.zip .)
      fi
      SUBMIT_JAR=$ROOT/spark-jitudf-bench/target/spark-jitudf-bench-0.1.0-SNAPSHOT.jar NO_TORNADO_OPTS=1 \
        ./scripts/run-spark.sh ai.beestream.jitudf.bench.movielens.PrepareData "$D/ml-25m" "$D/ml-prepared" | tail -3
    fi
    OUT=$D/results; rm -rf "$OUT"; mkdir -p "$OUT"
    export BENCH_MASTER=${BENCH_MASTER:-local[$(nproc)]}
    ARMS="cpu rapids tornado"; [ "$CPU_ONLY" = 1 ] && ARMS="cpu"
    for arm in $ARMS; do
      say "arm $arm"
      BENCH_EXTRA_OPTS="-Dapp.data=$D/ml-prepared -Dapp.mode=$arm -Dapp.seeds=${SEEDS:-2000} -Dapp.pool=${POOL:-5000} -Dapp.warmups=1 -Dapp.runs=3 -Dapp.out=$OUT -Dapp.tag=beestream -Dapp.partitions=$(nproc)" \
        ./scripts/run-spark.sh ai.beestream.jitudf.bench.movielens.Benchmark 2>&1 | grep -E "^RESULT|GPU-EXCLUSIVE" || true
    done
    python3 - "$OUT" "$BEESTREAM_RESULTS/spark.csv" "$(gpu_info)" "$(instance)" <<'EOF'
import csv, glob, os, sys, datetime
out, dst, gpu, inst = sys.argv[1:5]
rows = [r for r in csv.DictReader(open(os.path.join(out, "runs.csv"))) if r["phase"] == "warm"]
def ranking(mode):
    f = sorted(glob.glob(os.path.join(out, f"output_{mode}_*.csv")))
    return [(r["seedId"], r["rk"], r["candId"], float(r["score"])) for r in csv.DictReader(open(f[0]))] if f else None
ref = ranking("cpu")
fresh = not os.path.exists(dst)
with open(dst, "a", newline="") as fh:
    w = csv.writer(fh)
    if fresh: w.writerow(["engine", "workload", "arm", "run", "seconds", "answer", "gpu", "instance", "date"])
    for r in rows:
        mine = ranking(r["mode"])
        same = mine is not None and ref is not None and len(mine) == len(ref) and all(
            a[:3] == b[:3] and abs(a[3] - b[3]) <= 1e-9 * max(1, abs(b[3])) for a, b in zip(mine, ref))
        w.writerow(["spark", f"movielens-25m-{r['pairs']}pairs", r["mode"] + "/" + r["udf_path"], r["run_index"],
                    f"{float(r['millis']) / 1000:.3f}", "same" if same else "DIFFERS", gpu, inst,
                    datetime.datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ")])
        print(f"  {r['mode']:8} run {r['run_index']}: {float(r['millis']) / 1000:7.2f} s  udf={r['udf_path']}  ranking {'same as CPU' if same else 'DIFFERS'}")
EOF
    grep -q DIFFERS "$BEESTREAM_RESULTS/spark.csv" && { say "same answers: NO"; exit 1; } || say "same answers: yes" ;;
  shell) exec bash ;;
  *) echo "usage: $0 demo|bench|shell"; usage_common; exit 1 ;;
esac
