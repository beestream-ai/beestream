# Shared helpers for the engine images' entrypoints (sourced).
export LD_LIBRARY_PATH="$(cat /opt/cudf/ld_library_path):${TORNADOVM_HOME}/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
BEESTREAM_RESULTS=${BEESTREAM_RESULTS:-/results}
mkdir -p "$BEESTREAM_RESULTS" 2>/dev/null || BEESTREAM_RESULTS=/tmp/results && mkdir -p "$BEESTREAM_RESULTS"

say() { printf '\033[1;33m==>\033[0m %s\n' "$*"; }

# BEESTREAM_CPU_ONLY=1: run only the engine's own CPU arm (the baseline on a CPU instance, no GPU needed)
CPU_ONLY=${BEESTREAM_CPU_ONLY:-0}

# gpu_info: the GPU this runs on, or a clear message when there is none
gpu_info() {
  if [ "$CPU_ONLY" = 1 ]; then echo "none (CPU only, $(nproc) vCPUs)"; return; fi
  if ! nvidia-smi -L >/dev/null 2>&1; then
    echo "No NVIDIA GPU is visible. Run with: docker run --gpus all ..." >&2
    echo "(and the NVIDIA Container Toolkit installed on the host)" >&2
    exit 2
  fi
  nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader | head -1
}

# instance: the cloud instance type when on EC2 (IMDSv2), else the host name
instance() {
  local t
  t=$(curl -s -m 1 -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 60' 2>/dev/null) &&
    curl -s -m 1 -H "X-aws-ec2-metadata-token: $t" http://169.254.169.254/latest/meta-data/instance-type 2>/dev/null && return
  hostname
}

# record ENGINE WORKLOAD ARM RUN SECONDS ANSWER: one CSV row per timed run in $BEESTREAM_RESULTS/<engine>.csv
record() {
  local f="$BEESTREAM_RESULTS/$1.csv"
  [ -s "$f" ] || echo "engine,workload,arm,run,seconds,answer,gpu,instance,date" > "$f"
  echo "$1,$2,$3,$4,$5,$6,\"$(gpu_info)\",$(instance),$(date -u +%FT%TZ)" >> "$f"
}

usage_common() {
  cat <<EOF
  demo     small data: run on the GPU and on the engine's own path, check the answers (minutes)
  bench    the full workload behind RESULTS.md, 3 runs per arm, CSV in /results (mount it: -v \$PWD:/results)
  shell    a shell in the image
EOF
}
