<p align="center">
  <picture>
    <source srcset="docs/img/logo-dark.svg" media="(prefers-color-scheme: dark)">
    <img src="docs/img/logo.svg" alt="beestream.ai" width="360">
  </picture>
</p>

<h3 align="center">GPU table maintenance for Apache Iceberg and Apache Paimon: the engine's exact answer, or the engine does it.</h3>

<p align="center">
Compaction, CDC delete conversion and primary-key merges on an NVIDIA GPU, plugged in through each engine's own
extension point. The same layer also runs Spark UDFs that RAPIDS sends back to the CPU, Flink SQL operators, Trino
queries over Iceberg and Fluss tiering writes. Anything it cannot do exactly goes back to the engine, with the reason.
</p>

<picture>
  <source srcset="docs/img/overview-dark.svg" media="(prefers-color-scheme: dark)">
  <img src="docs/img/overview.svg" alt="Six engines (Spark, Flink, Trino, Iceberg, Paimon, Fluss), each with the extension point it plugs into and its upstream status, above one GPU layer (TornadoVM-compiled Java, cuDF and cuVS kernels, a CPU twin, and the rule: exact or hand back), above an NVIDIA GPU">
</picture>

**[Verify a Spark UDF or an Iceberg rewrite](use/first-run)** · [Recalculate compute cost and break-even time from the raw CSVs](use/first-run#what-would-it-cost)

## Table maintenance on AWS

One GPU instance against the same engine on a 32-vCPU Xeon 6, same data, every answer checked equal, AWS on-demand
prices (December 2026). Cost per run is price times time: the GPU instance costs more per hour, so it is cheaper per
run only when it is fast enough, and the table shows both prices.

| Maintenance | GPU (instance, $/h) | GPU time | Xeon 6 `m8id.8xlarge` ($2.22/h) | Faster | Cost per run |
|---|---|---|---|---|---|
| Iceberg sorted compaction, TPC-DS SF100 `store_sales` (282M rows), 3 delete layouts | L40S `g6e.4xlarge` ($3.19) | 26-28 s | 77-83 s (Spark 3.5) | **3.0x** | **51-53% lower** |
| Paimon primary-key compaction, TPC-H `lineitem` SF10 (60M rows) after 4 TPC-H refresh rounds (RF1/RF2) | L4 `g6.2xlarge` ($0.98) | 9.9 s | 10.5-11.2 s (16 writers) | 1.1x | **58% lower** |
| Paimon, same | L40S `g6e.2xlarge` ($2.24) | 9.7 s | 10.5-11.2 s | 1.1x | 6% lower |

The Paimon row is a standard workload, TPC-H kept current by its own refresh functions: one GPU writer on an
8-vCPU host matches 16 CPU writers on 32 vCPUs, and is 3.6x faster than Paimon on its own host's 8 vCPUs (34.7-35.6 s);
same table digest on every arm and every instance. The saving comes from the cheaper host: the L4's $0.98/h. **What an operation avoids** is a different kind of number: turning Iceberg CDC equality deletes
into deletion vectors took 0.48 s against 76.5 s for Spark's rewrite (160x, 99% lower cost), because it writes a
delete vector instead of rewriting the data, not because the GPU is 160x faster.

## The same layer, applied elsewhere

| Engine | Workload | GPU (instance, $/h) | GPU time | Xeon 6 ($2.22/h) | Faster | Cost per run |
|---|---|---|---|---|---|---|
| Spark | 10M MovieLens pairs through a UDF the RAPIDS Accelerator cannot compile | L4 `g6.2xlarge` ($0.98) | 43.1 s | 129.1 s | **3.0x** | **85% lower** |
| Flink | SQL, nearest of 20 depots over 20M points (whole job) | L4 `g6.2xlarge` ($0.98) | 16.0 s | 30.2 s | **1.9x** | **77% lower** |
| Trino | TPC-H over Iceberg, the aggregation queries q01 q06 q12 q14 (SF10 and SF30, warm, best of 3) | L40S `g6e.2xlarge` ($2.24) | 0.04-0.14 s | 0.18-0.77 s | **3.6-9.5x** | **72-89% lower** |
| Trino | TPC-H, all 22 queries, total (SF10 / SF30) | L40S `g6e.2xlarge` ($2.24) | 27.2 s / 89.8 s | 15.0 s / 39.0 s | 0.55x / 0.43x | 83% / 133% higher |
| Trino | TPC-H, all 22 queries, total (SF10) | L4 `g6.2xlarge` ($0.98) | 32.1 s | 15.0 s | 0.47x | 5% lower |
| jitSQL | TPC-H, all 22 queries, tables in memory (SF10, sum of medians) | L4 `g6.2xlarge` ($0.98) | 0.33 s | 0.90 s (jitSQL's CPU mode) | **2.7x** | **84% lower** |
| jitSQL | TPC-H, all 22 queries, tables in memory (SF10, sum of medians) | L40S `g6e.2xlarge` ($2.24) | 0.24 s | 0.90 s | **3.7x** | **73% lower** |
| jitSQL | TPC-H, all 22 queries from Parquet (SF10) | L4 `g6.2xlarge` ($0.98) | 8.9 s | 3.1 s (jitSQL's CPU mode; DuckDB 3.8 s, Spark 29.2 s) | 0.35x | 25% higher |
| Spark + RAPIDS (for reference) | the same 22 queries from Parquet (SF10), stock RAPIDS Accelerator 26.08 | L4 `g6.2xlarge` ($0.98) | 31.8 s | 29.2 s (Spark on the CPU) | 0.92x | 52% lower |
| jitSQL | TPC-H, all 22 queries, tables in memory (SF100) | A10G `g5.8xlarge` ($2.90) | 2.1 s | 7.2 s (jitSQL's CPU mode; DuckDB 24.6 s, Spark 306.7 s) | **3.4x** | **62% lower** |

On TPC-H's 22 queries the jit connector answers every one exactly, but only the filtered aggregations run on the
GPU; the joins and large group-bys stay on Trino's CPU operators, and on an 8-vCPU GPU host those make the whole
suite slower than Trino on the 32-vCPU Xeon. jitSQL, a whole SQL engine whose kernels run on the GPU or, as Vector
API code, on the CPU, answers all 22 exactly in every mode (checked against DuckDB): with the tables held on the GPU
the suite takes 0.33 s on one L4, 96x faster than Spark with the RAPIDS Accelerator on the same GPU (31.8 s); from
Parquet files decoding on the host's 8 vCPUs dominates and the 32-vCPU Xeon wins.
The Spark and Flink rows are workloads we chose (TPC-DS-based runs are
next); every other row is a standard benchmark. The L4 and `g6e.2xlarge` rows ran in us-east-1 and are priced there,
the others in eu-north-1. Rules: GPU time is the slowest of three warm runs, CPU time the fastest. Every run is in
[results/](results/), and can be rerun with one command per instance ([RESULTS.md](RESULTS.md#rerun-any-of-it)).

<picture>
  <source srcset="docs/img/aws-cost-dark.svg" media="(prefers-color-scheme: dark)">
  <img src="docs/img/aws-cost.svg" alt="Percent lower cost per run on the GPU instance than on the CPU instance, at on-demand prices, per engine">
</picture>

## Try it

Any Linux machine with an NVIDIA GPU (Ampere or newer, driver 580+, Docker with the NVIDIA Container Toolkit).
Each image builds the project at a pinned commit, generates its own data, runs the work on the GPU and on the
engine's own CPU path, and checks that the answers are the same. The prebuilt images are not published yet, so build
them first (about 15 minutes for the base, a few for each engine):

```bash
git clone https://github.com/beestream-ai/beestream && cd beestream
docker build -t ghcr.io/beestream-ai/beestream-demo:base bench/base
docker build -t ghcr.io/beestream-ai/beestream-demo:iceberg bench/iceberg     # or paimon, spark, flink, trino
docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:iceberg demo   # compaction + CDC deletes
```

Each ends with `same answers: yes`. `bench` instead of `demo` runs the full workload behind the numbers above.

## Use it in your own application

[use/](use/README.md) has one page per engine: install, the one setting or line that turns it on, how to check it
really runs on the GPU, what stays on the CPU, and how to size it, all as run on AWS. How it compares with RAPIDS,
Gluten, Comet, Sirius and Starburst Torin, and exactly what each engine supports: [COMPARE.md](COMPARE.md).

## The projects

| Engine | What runs on the GPU | Plugs in through | Upstream | Repository |
|---|---|---|---|---|
| Apache Iceberg | merge-on-read scans, compaction, CDC delete conversion, GDPR erasure | Spark read and rewrite providers; or a CLI | [#18897](https://github.com/apache/iceberg/pull/18897), [#18898](https://github.com/apache/iceberg/pull/18898) open | [jitIceberg](https://github.com/beestream-ai/jitIceberg), [jitIceberg-maint](https://github.com/beestream-ai/jitIceberg-maint) |
| Apache Paimon | primary-key compaction | `CompactRewriterFactory` (Paimon 2.1) | [#11209](https://github.com/apache/paimon/pull/11209) merged, [#11211](https://github.com/apache/paimon/pull/11211) open | [jitPaimon](https://github.com/beestream-ai/jitPaimon) |
| Apache Spark | JVM UDFs the RAPIDS Accelerator declines | the RAPIDS UDF fallback | fork; PR to come | [spark-jitudf](https://github.com/beestream-ai/spark-jitudf), [cudf-spark](https://github.com/beestream-ai/cudf-spark) |
| Apache Flink | batch SQL operators, from plain SQL | a planner accelerator SPI | fork; FLIP to file | [flink-jitsql](https://github.com/beestream-ai/flink-jitsql), [flink](https://github.com/beestream-ai/flink/tree/gpu-offload) |
| Trino | filtered aggregations and joins over Iceberg | connector `applyFilter/Projection/Aggregation/Join` | [#32190](https://github.com/trinodb/trino/pull/32190), [#32191](https://github.com/trinodb/trino/pull/32191) open | [jitTrino](https://github.com/beestream-ai/jitTrino) |
| jitSQL | a whole columnar SQL engine: TPC-H and TPC-DS plans compiled to GPU kernels, or to Vector API code on the CPU | its plan API; Calcite, Flink, Spark, Kylin and Arrow integrations | standalone | [jitSQL](https://github.com/beestream-ai/jitSQL) |
| Apache Fluss | lake tiering writes (Arrow to Parquet) | the lake tiering factory | [#5223](https://github.com/apache/fluss/pull/5223), [#5226](https://github.com/apache/fluss/issues/5226), [#5227](https://github.com/apache/fluss/discussions/5227) | measured, see [#5227](https://github.com/apache/fluss/discussions/5227) |

Who this is for and why: [PITCH.md](PITCH.md). Every extension point and where it stands upstream:
[SPIS.md](SPIS.md). How it works: [DESIGN.md](DESIGN.md). What was measured, where and how: [RESULTS.md](RESULTS.md).
One runnable example per engine: [EXAMPLES.md](EXAMPLES.md).

## Exact, or handed back

<picture>
  <source srcset="docs/img/handoff-still.png" media="(prefers-color-scheme: light) and (prefers-reduced-motion: reduce)">
  <source srcset="docs/img/handoff-dark-still.png" media="(prefers-reduced-motion: reduce)">
  <source srcset="docs/img/handoff.gif" media="(prefers-color-scheme: light)">
  <img src="docs/img/handoff-dark.gif" width="800" alt="Work items drop from Spark, Flink, Trino, Iceberg, Paimon and Fluss into the GPU layer: sorted compaction, primary-key compaction, a UDF with a loop, a grouped SUM, a fare anomaly score, CDC delete conversion and a lake tiering write run on the GPU with the same answer. Three are handed back to their engine with the reason: a Paimon partial-update merge engine, a CASE over joined rows in Trino, and a Spark UDF that calls an HTTP client. Counters end at 7 on the GPU and 3 handed back.">
</picture>

Each engine keeps its planner, its APIs, its formats and its commits. The GPU layer takes only the work it can do
with the engine's exact answer; everything else stays on the engine's CPU path, and the engine is told why.
Without a GPU, every engine runs exactly as before.

## Status

Prototypes, measured and tested against each engine's own answers, not production hardened. Proposed upstream
where the engine has, or needs, an extension point. Apache Spark, Apache Flink, Apache Iceberg, Apache Paimon and
Apache Fluss are trademarks of the Apache Software Foundation; Trino is a trademark of the Trino Software
Foundation; NVIDIA, CUDA and RAPIDS are trademarks of NVIDIA. This repository is not endorsed by them.

Built on [TornadoVM](https://github.com/beehive-lab/TornadoVM) and NVIDIA RAPIDS
([cuDF](https://github.com/NVIDIA/cudf), [cuVS](https://github.com/rapidsai/cuvs)). Related:
[Xolve](https://github.com/paulk-asert/xolve), a JVM-native composable execution engine that runs on TornadoVM,
and [jitJVector](https://github.com/beestream-ai/jitJVector), GPU-built JVector vector indexes (2.0-5.2x faster builds on AWS,
measured in its own repository). [beestream.ai](https://beestream.ai)

Apache-2.0.
