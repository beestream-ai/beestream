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
  bench)   # nearest of 20 depots (20 haversines per row) over ROWS points read from CSV, whole job timed;
           # the risk-scoring example is bound by reading its input, so it measures the source, not the device
    say "nearest-depot SQL on $(gpu_info)"
    EX=$(ls flink-jitsql-bench/target/flink-jitsql-bench-*-SNAPSHOT.jar | grep -vE -- '-sources|-javadoc|original-' | head -1)
    PROV=$(ls flink-jitsql-plugin/target/flink-jitsql-plugin-*.jar | grep -vE -- '-sources|-javadoc|original-' | head -1)
    CP=$(cat flink-jitsql-bench/target/.runtime-classpath)
    P=${PARALLELISM:-$(nproc)}
    # the accelerator's decision and the provider's reasons, logged, so a declined offload says why
    LOGCONF=$(mktemp -d); cat > "$LOGCONF/log4j2.properties" <<'L4J'
rootLogger.level = WARN
rootLogger.appenderRef.console.ref = C
appender.console.name = C
appender.console.type = CONSOLE
appender.console.layout.type = PatternLayout
appender.console.layout.pattern = %-5p %c{1} - %m%n
logger.decision.name = org.apache.flink.table.runtime.gpu
logger.decision.level = INFO
logger.provider.name = ai.beestream.flink.jitsql
logger.provider.level = INFO
logger.planner.name = org.apache.flink.table.planner.plan.nodes.exec.processor
logger.planner.level = INFO
L4J
    CP="$LOGCONF:$CP"
    for rows in ${ROWS_LIST:-20000000}; do
      D=${WORK:-/work}/points-$rows
      ARMS="gpu flink-cpu"; [ "$CPU_ONLY" = 1 ] && ARMS="flink-cpu"
      for arm in $ARMS; do
        flag=$([ $arm = gpu ] || echo --cpu)
        say "rows=$rows arm=$arm parallelism=$P"
        for r in 0 1 2 3; do   # run 0 writes the points (first arm only) and warms the page cache; not recorded
          t0=$(date +%s.%N)
          "$JAVA_HOME/bin/java" "@$TORNADO_SDK/tornado-argfile" -Dtornado.enable.fma=false -Dapproximate.projections=true $([ $arm = gpu ] && [ $r = 0 ] && echo -Dtornado.printKernel=true) -Xmx${HEAP:-20g} \
            -cp "$EX:$PROV:$CP" ai.beestream.flink.jitsql.bench.HaversineSQLExample $flag --parallelism "$P" "$rows" "$D" \
            > "/tmp/hav-$rows-$arm-$r.log" 2>&1 || { say "run failed"; tail -20 "/tmp/hav-$rows-$arm-$r.log"; exit 1; }
          if [ $arm = gpu ] && [ $r = 0 ] && ! grep -q "__global__" "/tmp/hav-$rows-$arm-$r.log"; then
            say "the accelerator declined the query (no kernel generated)"; grep -iE "declin|refus|accelerat|offload" "/tmp/hav-$rows-$arm-$r.log" | head -20; exit 1
          fi
          s=$(awk -v a="$t0" -v b="$(date +%s.%N)" 'BEGIN{printf "%.3f", b-a}')
          ans=$(grep -E '^\| +[0-9]' "/tmp/hav-$rows-$arm-$r.log" | tr -d '|' | awk '{print $1, $2, $3}')
          printf '  run %d  %8.3f s  %s\n' "$r" "$s" "$ans"
          [ "$r" -gt 0 ] && record flink "nearest-depot-20-${rows}rows" "$arm" "$r" "$s" "$(echo $ans | tr ' ' '/')"
          echo "$ans" > "/tmp/hav-$rows-$arm.ans"
        done
      done
      if [ "$CPU_ONLY" != 1 ]; then
        python3 - "/tmp/hav-$rows-gpu.ans" "/tmp/hav-$rows-flink-cpu.ans" <<'PY' || { say "same answers: NO"; exit 1; }
import sys
a, b = (open(f).read().split() for f in sys.argv[1:3])
ok = len(a) == 3 and a[0] == b[0] and all(abs(float(x) - float(y)) <= 1e-9 * max(1.0, abs(float(y))) for x, y in zip(a[1:], b[1:]))
print("  gpu", a, "cpu", b); sys.exit(0 if ok else 1)
PY
      fi
    done
    say "same answers: yes (count equal; nearest and farthest km within 1e-9 relative)" ;;
  shell) exec bash ;;
  *) echo "usage: $0 demo|bench|shell"; usage_common; exit 1 ;;
esac
