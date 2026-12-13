#!/usr/bin/env bash
# jitTrino in one command: Trino 484 on this machine, TPC-H written into Iceberg by Trino itself (standard column
# names), then all 22 TPC-H queries (Trino's own product-test SQL, bench/trino/tpch/) through Trino's Iceberg
# connector (catalog iceberg) and through the jit connector (catalog jit), answers compared (equal, or within 1e-9
# relative for sums taken in a different order). Queries the jit connector cannot answer on the GPU run on the Iceberg
# connector's path; they are timed all the same, so the 22-query total is what a user would see.
#   demo    TPC-H SF1
#   bench   TPC-H SF10, and SF30 on hosts of 60 GB or more; 1 warm-up + best of 3 per query and catalog
set -euo pipefail
MODE=${1:-demo}
source /opt/beestream/common.sh
case "$MODE" in
  demo)  SCALES="1"; REPEAT=3 ;;
  bench) SCALES=${SCALES:-$( [ "$(awk '/MemTotal/ {print int($2 / 1048576)}' /proc/meminfo)" -ge 60 ] && echo "10 30" || echo 10 )}
         REPEAT=3 ;;   # SF30 needs a host of 60 GB or more
  shell) exec bash ;;
  *) echo "usage: $0 demo|bench|shell"; usage_common; exit 1 ;;
esac
say "jitTrino $MODE on $(gpu_info)"
E=$JITTRINO/env; S=$E/trino-server-484
MEM_GB=$(awk '/MemTotal/ {print int($2 / 1048576)}' /proc/meminfo)
HEAP=${HEAP:-$(( MEM_GB * 60 / 100 ))G}
sed -i "s/^-Xmx.*/-Xmx$HEAP/" "$S/etc/jvm.config"
sed -i "s/^query.max-memory=.*/query.max-memory=$(( ${HEAP%G} * 65 / 100 ))GB/; s/^query.max-memory-per-node=.*/query.max-memory-per-node=$(( ${HEAP%G} * 65 / 100 ))GB/" "$S/etc/config.properties"
# TPC-H with the standard column names (l_orderkey, ...), which the 22 queries use
printf 'connector.name=tpch\ntpch.column-naming=STANDARD\n' > "$S/etc/catalog/tpchstd.properties"
export JITTRINO_JAVA_HOME=$JAVA_HOME JITTRINO_TORNADOVM_HOME=$TORNADOVM_HOME CUDF_LD=$(cat "$CUDF_LD_FILE")
if [ "$CPU_ONLY" != 1 ]; then
  # The engine mirrors its GPU tables in JVM direct memory, capped by default at the heap size: keep the GPU budget
  # well below it (on one L40S, 35 GB of device memory under a 36 GB heap ran q12 at SF30 out of direct memory
  # after SF10; 20 GB passed every query).
  CARD_GB=$(( $(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits | head -1) * 80 / 100 / 1024 ))
  CAP_GB=$(( ${HEAP%G} * 55 / 100 ))
  export DEVICE_MEMORY=${DEVICE_MEMORY:-$(( CARD_GB < CAP_GB ? CARD_GB : CAP_GB ))GB}
fi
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
TABLES="lineitem orders customer part partsupp supplier nation region"
QN=(); for i in $(seq -w 1 22); do QN+=("q$i"); done
for sf in $SCALES; do
  # The queries name the tables unqualified, in the schema the comparison connects to (tpch): each scale's tables
  # replace the previous scale's there, so the SQL runs exactly as Trino's product tests have it.
  say "TPC-H SF$sf into Iceberg (iceberg.tpch, standard column names)"
  q "CREATE SCHEMA IF NOT EXISTS iceberg.tpch" >/dev/null
  for t in $TABLES; do
    q "DROP TABLE IF EXISTS iceberg.tpch.$t" >/dev/null
    q "CREATE TABLE iceberg.tpch.$t AS SELECT * FROM tpchstd.sf$sf.$t" >/dev/null
  done
  # one query per line
  Qs=$(mktemp)
  for n in "${QN[@]}"; do
    grep -v '^\s*--' "/opt/beestream/tpch/$n.sql" | tr '\n' ' ' | sed -E 's/;\s*$//; s/\s+/ /g' >> "$Qs"
    echo >> "$Qs"
  done
  if [ "$CPU_ONLY" = 1 ]; then
    total=0; n=0
    while IFS= read -r sql; do
      out=$("$JAVA_HOME/bin/java" -Drepeat=$((REPEAT + 1)) -Durl="jdbc:trino://127.0.0.1:8085/iceberg/tpch?user=bench" \
               -cp "$E/trino-jdbc-484.jar" "$JITTRINO/bench/Q.java" "$sql" 2>&1 || true)
      best=$(grep -E '^[0-9.]+ s, ' <<< "$out" | tail -n +2 | awk '{print $1}' | sort -g | head -1 || true)
      [ -n "$best" ] || { say "${QN[$n]} failed on the Iceberg connector"; grep -m3 -iE "exception|error" <<< "$out" | cut -c1-300; exit 1; }
      record trino "tpch-sf$sf-${QN[$n]}" iceberg-best-of-$REPEAT 1 "$best" cpu-only
      total=$(awk -v a="$total" -v b="$best" 'BEGIN{printf "%.3f", a + b}')
      printf '  %-4s iceberg %s s\n' "${QN[$n]}" "$best"; n=$((n + 1))
    done < "$Qs"
    record trino "tpch-sf$sf-all22" iceberg-sum-of-best 1 "$total" cpu-only
    say "SF$sf: 22 queries, $total s"
    continue
  fi
  say "queries: iceberg vs jit, SF$sf"
  # full log kept beside the CSV; a failed query must not stop the ones that passed from being recorded
  (cd "$JITTRINO/bench" && REPEAT=$REPEAT ./compare.sh "$Qs" 2>&1) | tee "/tmp/compare-sf$sf.log" | cut -c1-120 || true
  cp "/tmp/compare-sf$sf.log" "$BEESTREAM_RESULTS/trino-compare-sf$sf.log" 2>/dev/null || true
  n=0; jsum=0; isum=0; same=0
  # one verdict line per query, in order; a FAIL keeps its place so the later queries keep their names
  while read -r verdict _ jt _ it rest; do
    qn=${QN[$n]}; n=$((n + 1))
    [ "$verdict" = SAME ] || continue
    same=$((same + 1))
    record trino "tpch-sf$sf-$qn" iceberg-best-of-$REPEAT 1 "${it%s}" same
    record trino "tpch-sf$sf-$qn" jit-best-of-$REPEAT 1 "${jt%s}" same
    jsum=$(awk -v a="$jsum" -v b="${jt%s}" 'BEGIN{printf "%.3f", a + b}')
    isum=$(awk -v a="$isum" -v b="${it%s}" 'BEGIN{printf "%.3f", a + b}')
  done < <(grep -E '^(SAME|DIFF|FAIL) ' "/tmp/compare-sf$sf.log")
  if grep -qE '^DIFF ' "/tmp/compare-sf$sf.log"; then say "same answers: NO"; exit 1; fi
  if [ "$same" = 22 ]; then
    record trino "tpch-sf$sf-all22" iceberg-sum-of-best 1 "$isum" same
    record trino "tpch-sf$sf-all22" jit-sum-of-best 1 "$jsum" same
    say "SF$sf: all 22 queries, jit $jsum s, iceberg $isum s"
  else
    say "SF$sf: $((22 - same)) of 22 queries failed (see trino-compare-sf$sf.log)"; FAILED=1
  fi
done
[ "${FAILED:-0}" = 1 ] && { say "answers that came back are the same; some queries failed"; exit 1; }
say "same answers: yes"
"$S/bin/launcher" stop >/dev/null 2>&1 || true
echo "CSV: $BEESTREAM_RESULTS/trino.csv"
