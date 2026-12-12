#!/usr/bin/env bash
# jitIceberg Maintenance in one command.
#   demo    a 16M-row Iceberg warehouse with deletes: convert CDC equality deletes to deletion vectors, compact, and
#           erase keys (GDPR), each verified against Iceberg's own reader (a few minutes)
#   bench   TPC-DS SF100 store_sales (282M rows), three delete layouts: sorted compaction and equality-delete removal,
#           jitmaint on the GPU vs Spark 3.5.9 with Iceberg's own procedures (the AWS results; a few hours with
#           data generation). SF=10 for a shorter run: docker run ... -e SF=10 ... bench
set -euo pipefail
MODE=${1:-demo}
source /opt/beestream/common.sh
export JAVA_HOME=$JAVA21_HOME
case "$MODE" in
  demo)
    say "jitIceberg Maintenance quickstart on $(gpu_info)"
    jitmaint quickstart --warehouse ${WORK:-/work}/iceberg-quickstart 2>&1 | tee /tmp/qs.log
    grep -q "quickstart done" /tmp/qs.log && say "same answers: yes (every step verified against Iceberg's reader)" \
      || { say "same answers: NO"; exit 1; } ;;
  bench)
    if [ "$CPU_ONLY" = 1 ]; then   # the Spark baseline only, on a CPU instance
      bash /opt/bench/reproduce.sh "${WORK:-/work}" "${SF:-100}" data
      bash /opt/bench/reproduce.sh "${WORK:-/work}" "${SF:-100}" spark
    else
      bash /opt/bench/reproduce.sh "${WORK:-/work}" "${SF:-100}" all
    fi
    cp "${WORK:-/work}/results-sf${SF:-100}/"*.csv "${WORK:-/work}/results-sf${SF:-100}/summary.md" "$BEESTREAM_RESULTS/" 2>/dev/null || true ;;
  shell) exec bash ;;
  *) echo "usage: $0 demo|bench|shell"; usage_common; exit 1 ;;
esac
