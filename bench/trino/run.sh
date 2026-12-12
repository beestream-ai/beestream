#!/usr/bin/env bash
# jitTrino in one command: Trino 484 on this machine, TPC-H written into Iceberg by Trino itself, then TPC-H q1, q3,
# q6, q12 and q14 through Trino's Iceberg connector (catalog iceberg) and through the jit connector (catalog jit),
# answers compared (equal, or within 1e-9 relative for sums in a different order).
#   demo    TPC-H SF1 (a few minutes, most of it loading)
#   bench   TPC-H SF10 and SF30, 1 warm-up + best of 3 per query and catalog
set -euo pipefail
MODE=${1:-demo}
source /opt/beestream/common.sh
case "$MODE" in
  demo)  SCALES="1"; REPEAT=3 ;;
  bench) SCALES=${SCALES:-$( [ "$(awk '/MemTotal/ {print int($2 / 1048576)}' /proc/meminfo)" -ge 60 ] && echo "10 30" || echo 10 )}
         REPEAT=3 ;;   # SF30 needs a host of 60 GB or more (on 32 GB, q1 and q14 run out of query memory)
  shell) exec bash ;;
  *) echo "usage: $0 demo|bench|shell"; usage_common; exit 1 ;;
esac
say "jitTrino $MODE on $(gpu_info)"
E=$JITTRINO/env; S=$E/trino-server-484
MEM_GB=$(awk '/MemTotal/ {print int($2 / 1048576)}' /proc/meminfo)
HEAP=${HEAP:-$(( MEM_GB * 60 / 100 ))G}   # 60%: at 45% a 32 GB host ran q12 at SF10 out of query memory
sed -i "s/^-Xmx.*/-Xmx$HEAP/" "$S/etc/jvm.config"
sed -i "s/^query.max-memory=.*/query.max-memory=$(( ${HEAP%G} * 65 / 100 ))GB/; s/^query.max-memory-per-node=.*/query.max-memory-per-node=$(( ${HEAP%G} * 65 / 100 ))GB/" "$S/etc/config.properties"
export JITTRINO_JAVA_HOME=$JAVA_HOME JITTRINO_TORNADOVM_HOME=$TORNADOVM_HOME CUDF_LD=$(cat "$CUDF_LD_FILE")
[ "$CPU_ONLY" = 1 ] || export DEVICE_MEMORY=${DEVICE_MEMORY:-$(( $(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits | head -1) * 80 / 100 / 1024 ))GB}
if [ "$CPU_ONLY" = 1 ]; then
  say "starting Trino, Iceberg connector only (heap $HEAP)"
  rm -rf "$S/plugin/jit" "$S/etc/catalog/jit.properties"
  sed -i '/tornado-argfile\|tornado.device.memory/d' "$S/etc/jvm.config"
  PATH="$JAVA_HOME/bin:$PATH" "$S/bin/launcher" restart >/dev/null
  for _ in $(seq 1 90); do curl -s localhost:8085/v1/info | grep -q '"starting":false' && break; sleep 2; done
else
  say "starting Trino (heap $HEAP, device memory $DEVICE_MEMORY)"
  cd "$JITTRINO" && scripts/deploy.sh "$S" "$E/warehouse" | tail -1
fi
q() { "$JAVA_HOME/bin/java" -cp "$E/trino-jdbc-484.jar" "$JITTRINO/bench/Q.java" "$@" 2>&1 | grep -v WARN; }
for sf in $SCALES; do
  say "TPC-H SF$sf into Iceberg"
  q "CREATE SCHEMA IF NOT EXISTS iceberg.tpch" >/dev/null
  for t in lineitem orders customer part; do
    q "CREATE TABLE IF NOT EXISTS iceberg.tpch.${t}_sf$sf AS SELECT * FROM tpch.sf$sf.$t" >/dev/null
  done
  Qs=$(mktemp)
  for n in 1 3 6 12 14; do
    src=$JITTRINO/bench/q$n.sql; [ "$sf" = 30 ] && [ -f "$JITTRINO/bench/q${n}_sf30.sql" ] && src=$JITTRINO/bench/q${n}_sf30.sql
    grep -v '^\s*$' "$src" | sed -E "s/_sf(10|30)\b/_sf$sf/g; s/@T/lineitem_sf$sf/g" | head -1 >> "$Qs"
  done
  if [ "$CPU_ONLY" = 1 ]; then
    QN=(q1 q3 q6 q12 q14); n=0
    while IFS= read -r sql; do
      best=$("$JAVA_HOME/bin/java" -Drepeat=$((REPEAT + 1)) -Durl="jdbc:trino://127.0.0.1:8085/iceberg/tpch?user=bench" \
               -cp "$E/trino-jdbc-484.jar" "$JITTRINO/bench/Q.java" "$sql" 2>&1 | grep -E '^[0-9.]+ s, ' | tail -n +2 | awk '{print $1}' | sort -g | head -1)
      record trino "tpch-sf$sf-${QN[$n]}" iceberg-best-of-$REPEAT 1 "$best" cpu-only
      printf '  %-4s iceberg %s s\n' "${QN[$n]}" "$best"; n=$((n + 1))
    done < "$Qs"
    continue
  fi
  say "queries: iceberg vs jit, SF$sf"
  # full log kept beside the CSV; a failed query must not stop the ones that passed from being recorded
  (cd "$JITTRINO/bench" && REPEAT=$REPEAT ./compare.sh "$Qs" "lineitem_sf$sf" 2>&1) | tee "/tmp/compare-sf$sf.log" | cut -c1-120 || true
  cp "/tmp/compare-sf$sf.log" "$BEESTREAM_RESULTS/trino-compare-sf$sf.log" 2>/dev/null || true
  QN=(q1 q3 q6 q12 q14); n=0
  # one verdict line per query, in order; a FAIL keeps its place so the later queries keep their names
  while read -r verdict _ jt _ it rest; do
    qn=${QN[$n]}; n=$((n + 1))
    [ "$verdict" = SAME ] || continue
    record trino "tpch-sf$sf-$qn" iceberg-best-of-$REPEAT 1 "${it%s}" same
    record trino "tpch-sf$sf-$qn" jit-best-of-$REPEAT 1 "${jt%s}" same
  done < <(grep -E '^(SAME|DIFF|FAIL) ' "/tmp/compare-sf$sf.log")
  if grep -qE '^DIFF ' "/tmp/compare-sf$sf.log"; then say "same answers: NO"; exit 1; fi
  if grep -qE '^FAIL ' "/tmp/compare-sf$sf.log"; then say "SF$sf: $(grep -c '^FAIL ' "/tmp/compare-sf$sf.log") queries failed (see trino-compare-sf$sf.log)"; FAILED=1; fi
done
[ "${FAILED:-0}" = 1 ] && { say "answers that came back are the same; some queries failed"; exit 1; }
say "same answers: yes"
"$S/bin/launcher" stop >/dev/null 2>&1 || true
echo "CSV: $BEESTREAM_RESULTS/trino.csv"
