#!/bin/bash
# EC2 user data: run the beestream benchmarks on this instance, copy the CSVs to S3, and shut down.
# Launch an instance with this as its user data (see bench/AWS.md). Set at the top, or with sed before launching:
ENGINES="${ENGINES:-paimon spark flink trino}"      # any of: iceberg paimon spark flink trino
RESULTS_S3="${RESULTS_S3:-}"                         # e.g. s3://my-bucket/beestream-results (instance role needs PutObject)
CPU_ONLY="${CPU_ONLY:-auto}"                         # auto: CPU-only when the instance has no NVIDIA GPU
# Works on the AWS Deep Learning Base AMI (GPU, Docker and the NVIDIA Container Toolkit installed) and on Amazon
# Linux 2023 for CPU instances (Docker is installed below).
set -x
exec > /var/log/beestream.log 2>&1
command -v docker >/dev/null || { dnf install -y docker || apt-get install -y docker.io; }
systemctl start docker
# the largest local NVMe as scratch, if there is one
dev=$(lsblk -dnpo NAME,MODEL,SIZE | awk '/Instance Storage/ {print $1}' | head -1)
mkdir -p /scratch
if [ -n "$dev" ] && ! mountpoint -q /scratch; then mkfs.xfs -f "$dev" && mount "$dev" /scratch; fi
GPU="--gpus all"; [ "$CPU_ONLY" = 1 ] && GPU=""
if [ "$CPU_ONLY" = auto ]; then nvidia-smi -L >/dev/null 2>&1 && CPU_ONLY=0 || { CPU_ONLY=1; GPU=""; }; fi
mkdir -p /scratch/results
for e in $ENGINES; do
  docker pull -q ghcr.io/beestream-ai/beestream-demo:$e
  docker run --rm $GPU --ipc host -e BEESTREAM_CPU_ONLY=$CPU_ONLY -v /scratch/work-$e:/work -v /scratch/results:/results \
    ghcr.io/beestream-ai/beestream-demo:$e bench > /scratch/results/$e.log 2>&1
  echo "$e exit $?" >> /scratch/results/status.txt
  docker rmi -f ghcr.io/beestream-ai/beestream-demo:$e >/dev/null; rm -rf /scratch/work-$e
  [ -n "$RESULTS_S3" ] && aws s3 sync /scratch/results "$RESULTS_S3/$(curl -s http://169.254.169.254/latest/meta-data/instance-type 2>/dev/null || hostname)/"
done
shutdown -h now
