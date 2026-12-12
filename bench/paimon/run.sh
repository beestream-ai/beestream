#!/usr/bin/env bash
# jitPaimon in one command: generate a primary-key table with overlapping sorted runs, compact every bucket with
# Paimon's own rewriter (1 and N writers) and with jitPaimon on the GPU, and check the tables are identical.
#   demo    2M keys, 3 rounds, 8 buckets (a few minutes)
#   bench   50M keys, 4 rounds, 32 buckets: 93M records in 800 files (the README's workload), 3 runs per arm
set -euo pipefail
source /opt/beestream/common.sh
MODE=${1:-demo}
case "$MODE" in
  demo)  ROWS=2000000;  ROUNDS=3; BUCKETS=8;  RUNS=1 ;;
  bench) ROWS=50000000; ROUNDS=4; BUCKETS=32; RUNS=3 ;;
  shell) exec bash ;;
  *) echo "usage: $0 demo|bench|shell"; usage_common; exit 1 ;;
esac
say "jitPaimon $MODE on $(gpu_info)"
export JITPAIMON_JAVA_HOME=$JAVA21_HOME JITPAIMON_TORNADOVM_HOME=$TORNADOVM_HOME CUDF_LD=$(cat "$CUDF_LD_FILE")
export HEAP=${HEAP:-24g} DEVICE_MEMORY=${DEVICE_MEMORY:-16GB}
CPU_WRITERS=${CPU_WRITERS:-$(( $(nproc) < 16 ? $(nproc) : 16 ))}
cd /opt/jitpaimon
W=${WORK:-/work}/paimon-$MODE; rm -rf "$W"; mkdir -p "$W"
say "generating $ROWS keys x $ROUNDS rounds in $BUCKETS buckets"
scripts/bench.sh generate --warehouse "$W/base" --rows "$ROWS" --rounds "$ROUNDS" --buckets "$BUCKETS" | tail -2
ARMS="cpu:1 cpu:$CPU_WRITERS gpu:1"
[ "$CPU_ONLY" = 1 ] && ARMS="cpu:1 cpu:$CPU_WRITERS"
for run in $(seq 0 "$RUNS"); do                     # run 0 is the warm-up, not recorded
  rm -rf "$W/runs"
  CHECKSUM="$ARMS" scripts/run-bench.sh "$W/base" "$W/runs" "$ARMS" > "$W/run-$run.log" 2>&1 || { cat "$W/run-$run.log"; exit 1; }
  [ "$run" = 0 ] && [ "$RUNS" -gt 0 ] && [ "$MODE" = bench ] && { say "warm-up done"; continue; }
  while read -r line; do
    case "$line" in
      compact*) arm=$(sed -E 's/compact engine=([a-z]+) writers=([0-9]+).*/\1:\2/' <<< "$line")
                secs=$(sed -E 's/.*: ([0-9.]+) s.*/\1/' <<< "$line") ;;
      checksum*) digest=$(sed -E 's/.*digest=([0-9a-f]+).*/\1/' <<< "$line")
                 record paimon "pk-compaction-${ROWS}x${ROUNDS}" "$arm" "$run" "$secs" "$digest"
                 printf '  %-8s %8.2f s   table digest %s\n' "$arm" "$secs" "$digest" ;;
    esac
  done < <(grep -E '^(compact|checksum)' "$W/run-$run.log")
  [ "$MODE" = demo ] && break
done
digests=$(grep -E '^checksum' "$W"/run-*.log | sed -E 's/.*digest=([0-9a-f]+).*/\1/' | sort -u | wc -l)
if [ "$digests" = 1 ]; then say "same answers: yes (every arm wrote the same table)"; else say "same answers: NO"; exit 1; fi
echo "CSV: $BEESTREAM_RESULTS/paimon.csv"
