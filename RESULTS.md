# Results

Every number here has a source. **AWS** numbers come from runs anyone can repeat with one command
([bench/AWS.md](bench/AWS.md)); **workstation** numbers come from each project's own README and are marked so.
New AWS runs for Paimon, Spark, Flink, Trino and Fluss are in progress; this page is regenerated from
[results/](results/) by `bench/summarize.py`, and every number in it is checked against the CSVs by
`bench/check_numbers.py`.

## Method

- **Instances** (AWS eu-north-1, on-demand prices of December 2026):

  | Role | Instance | Hardware | $/h |
  |---|---|---|---|
  | GPU | `g6e.4xlarge` | NVIDIA L40S 48 GB, 16 vCPUs, 128 GB | 3.187 |
  | GPU | `g5.4xlarge` | NVIDIA A10G 24 GB, 16 vCPUs, 64 GB | 1.722 |
  | GPU | `g6.4xlarge` | NVIDIA L4 24 GB, 16 vCPUs, 64 GB | 1.403 |
  | CPU baseline | `m8id.8xlarge` | Intel Xeon 6, 32 vCPUs, 128 GB | 2.218 |

- **Runs:** one discarded warm-up, then three measured runs; tables show the range. Speed-ups divide the
  baseline's fastest run by the GPU's slowest.
- **Answers:** every run is checked against the engine's own answer; a run with a different answer is a failure,
  not a data point.
- **Cost:** on-demand price per hour times the measured time.

## Apache Iceberg (AWS)

From [jitIceberg-maint/bench/REPORT.md](https://github.com/beestream-ai/jitIceberg-maint/blob/main/bench/REPORT.md).
TPC-DS SF100 `store_sales` (282M rows), sorted compaction, three delete layouts:

| | GPU, L40S `g6e.4xlarge` | Spark, same instance | Spark, Xeon 6 `m8id.8xlarge` |
|---|---|---|---|
| Sorted compaction | 26-28 s | 170-181 s | 77-83 s |
| Cost per run | 2.4 ¢ | | 4.9 ¢ |
| CDC equality deletes (5.8M rows) removed | 0.41-0.48 s (to deletion vectors) | 156 s (rewrite) | 77 s (rewrite) |

3x faster at half the cost against the CPU instance, every answer equal to Spark's. Plain reads are not where it
pays: the RAPIDS Accelerator reads faster.

## Apache Paimon (workstation; AWS run pending)

From [jitPaimon](https://github.com/beestream-ai/jitPaimon): full compaction of 93.3M records in 800 files into
49.4M rows in 32 buckets, one RTX 4090, 32-core host, one run per configuration, output digest identical:
GPU, 1 writer 3.78 s; Paimon, 1 writer 45.81 s; Paimon, 16 writers 6.58 s.

## Trino (workstation; AWS run pending)

From [jitTrino](https://github.com/beestream-ai/jitTrino): TPC-H q1, q3, q6, q12, q14 at SF10 and SF30 through
Trino 484's Iceberg connector, one RTX 4090, warm best of 5: 6-17x faster than the Iceberg connector, answers
equal to within 1e-9 relative.

## Apache Fluss (workstation)

From [apache/fluss discussion #5227](https://github.com/apache/fluss/discussions/5227): the lake writer is 52-86%
of a tiering round (i9-13900K); writing 512 MB of Arrow as ZSTD Parquet takes 7,308 ms with the Iceberg writer,
3,160 ms with Paimon's, and 224 ms with a cuDF writer on an RTX 4090.

## Apache Spark and Apache Flink (AWS runs pending)

The projects' own measurements are on laptop and desktop GPUs; their AWS runs (Spark: a UDF RAPIDS declines, on
MovieLens 25M; Flink: fare-anomaly scoring on NYC taxi trips) are in progress and will be published here.
