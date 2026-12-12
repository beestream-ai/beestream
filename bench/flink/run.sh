#!/usr/bin/env bash
# flink-jitsql in one command.
#   demo    the project's integration check: every operator shape the provider offloads, run on the GPU and on
#           Flink's own operators, compared row by row (a few minutes)
#   bench   risk scoring over generated transactions (a per-row score, then ranked), 4M and 16M rows; the same
#           SQL with the accelerator on and off, 1 warm-up + 3 runs each, row counts compared
set -euo pipefail
MODE=${1:-demo}
source /opt/beestream/common.sh
export TORNADO_SDK=$TORNADOVM_HOME JAVA_HOME=$JAVA21_HOME
cd "$JITSQL_ROOT"
case "$MODE" in
  demo)
    say "flink-jitsql integration check on $(gpu_info)"
    scripts/run-sql-demos.sh check 2>&1 | tee /tmp/check.log | grep -E "CHECK|PASS|FAIL" | tail -30
    if grep -qE "CHECKS: [0-9]+, FAILURES: 0" /tmp/check.log; then say "same answers: yes ($(grep -oE 'CHECKS: [0-9]+' /tmp/check.log | tail -1))"
    else say "same answers: NO"; tail -30 /tmp/check.log; exit 1; fi ;;
  bench)
    say "risk scoring on $(gpu_info)"
    EX=$(ls flink-jitsql-bench/target/flink-jitsql-bench-*-SNAPSHOT.jar | grep -vE -- '-sources|-javadoc|original-' | head -1)
    PROV=$(ls flink-jitsql-plugin/target/flink-jitsql-plugin-*.jar | grep -vE -- '-sources|-javadoc|original-' | head -1)
    CP=$(cat flink-jitsql-bench/target/.runtime-classpath)
    for rows in ${ROWS_LIST:-4000000 16000000}; do
      D=${WORK:-/work}/risk-$rows
      OFFLOADS="true false"; [ "$CPU_ONLY" = 1 ] && OFFLOADS="false"
      for offload in $OFFLOADS; do
        arm=$([ $offload = true ] && echo gpu || echo flink-cpu)
        say "rows=$rows arm=$arm"
        "$JAVA_HOME/bin/java" "@$TORNADO_SDK/tornado-argfile" -Dtornado.enable.fma=false -Xmx${HEAP:-24g} \
          -cp "$EX:$PROV:$CP" ai.beestream.flink.jitsql.bench.RiskScoringSQLExample \
          --rows "$rows" --data "$D" --offload $offload --runs 4 2>&1 | tee "/tmp/risk-$rows-$arm.log" | grep -E "^run " || true
        grep -E "^run " "/tmp/risk-$rows-$arm.log" | tail -n +2 | while read -r _ r ms _ rowsout; do
          record flink "risk-scoring-${rows}rows" "$arm" "$r" "$(awk -v m="$ms" 'BEGIN{printf "%.3f", m/1000}')" "${rowsout#rows=}"
        done
      done
      if [ "$CPU_ONLY" != 1 ]; then
        a=$(grep -E "^run " "/tmp/risk-$rows-gpu.log" | awk '{print $NF}' | sort -u); b=$(grep -E "^run " "/tmp/risk-$rows-flink-cpu.log" | awk '{print $NF}' | sort -u)
        [ "$a" = "$b" ] || { say "same answers: NO ($a vs $b)"; exit 1; }
      fi
    done
    say "same answers: yes (row counts equal; the demo's check compares rows one by one)" ;;
  shell) exec bash ;;
  *) echo "usage: $0 demo|bench|shell"; usage_common; exit 1 ;;
esac
