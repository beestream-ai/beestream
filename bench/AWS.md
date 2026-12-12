# Running the benchmarks on AWS

The numbers in [RESULTS.md](../RESULTS.md) come from these instances (eu-north-1, on-demand prices of December
2026). Every engine image runs the same way on each: `docker run ... bench`, one CSV row per timed run.

| Role | Instance | Hardware | vCPU / memory | $/h |
|---|---|---|---|---|
| GPU | `g6e.4xlarge` | NVIDIA L40S 48 GB | 16 / 128 GB | 3.187 |
| GPU | `g5.4xlarge` | NVIDIA A10G 24 GB | 16 / 64 GB | 1.722 |
| GPU | `g6.4xlarge` | NVIDIA L4 24 GB | 16 / 64 GB | 1.403 |
| CPU baseline | `m8id.8xlarge` | Intel Xeon 6 | 32 / 128 GB | 2.218 |

On each GPU instance the engine's own CPU path runs too (same host). The Xeon 6 instance is the comparison at a
similar price: the same image with `BEESTREAM_CPU_ONLY=1` runs only the engine's own arm.

## One instance, by hand

AMI: AWS Deep Learning Base AMI (Amazon Linux 2023, NVIDIA driver) for GPU instances, Amazon Linux 2023 for the CPU
one. Use at least 150 GB of root volume (the images are 8-12 GB each); the benchmarks use the instance-store NVMe.

```bash
# on the GPU instance
docker run --rm --gpus all --ipc host -v /mnt/nvme:/work -v $PWD/results:/results \
    ghcr.io/beestream-ai/beestream-demo:paimon bench          # or spark, flink, trino, iceberg

# on the CPU instance
docker run --rm --ipc host -e BEESTREAM_CPU_ONLY=1 -v /mnt/nvme:/work -v $PWD/results:/results \
    ghcr.io/beestream-ai/beestream-demo:paimon bench
```

## Unattended

[`aws/user-data.sh`](aws/user-data.sh) is EC2 user data that runs a list of engines, copies the CSVs to S3 and
shuts the instance down:

```bash
sed -e 's#^RESULTS_S3=.*#RESULTS_S3=s3://YOUR_BUCKET/beestream#' bench/aws/user-data.sh > /tmp/ud.sh
aws ec2 run-instances --instance-type g6e.4xlarge --image-id <Deep Learning Base AMI id> \
    --iam-instance-profile Name=YOUR_S3_WRITER_PROFILE --user-data file:///tmp/ud.sh \
    --instance-initiated-shutdown-behavior terminate \
    --block-device-mappings 'DeviceName=/dev/xvda,Ebs={VolumeSize=150}'
```

## From CSVs to tables and charts

```bash
aws s3 sync s3://YOUR_BUCKET/beestream results/aws/
python3 bench/summarize.py      # results/summary.md, results/summary.csv, docs/img/aws-*.svg
```

Time per instance, all four engines (Paimon, Spark, Flink, Trino) in a row: about 3-5 hours on a GPU instance,
2-4 hours on the CPU one. At the prices above, the whole set costs about $50-70.
