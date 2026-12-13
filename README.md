<p align="center">
  <picture>
    <source srcset="docs/img/logo-dark.svg" media="(prefers-color-scheme: dark)">
    <img src="docs/img/logo.svg" alt="beestream.ai" width="360">
  </picture>
</p>

<h3 align="center">Your data platform already has the GPU. Now its Java jobs can use it.</h3>

<p align="center">
GPU acceleration for the JVM data stack (Apache Spark, Apache Flink, Trino, Apache Iceberg, Apache Paimon and
Apache Fluss), each through the engine's own extension point, with the same answers or a hand-back to the engine.
</p>

<picture>
  <source srcset="docs/img/overview-dark.svg" media="(prefers-color-scheme: dark)">
  <img src="docs/img/overview.svg" alt="Six engines (Spark, Flink, Trino, Iceberg, Paimon, Fluss), each with the extension point it plugs into and its upstream status, above one GPU layer (TornadoVM-compiled Java, cuDF and cuVS kernels, a CPU twin, and the rule: exact or hand back), above an NVIDIA GPU">
</picture>

## Try it in one command

Any Linux machine with an NVIDIA GPU (Ampere or newer, driver 580+, Docker with the NVIDIA Container Toolkit).
Each image (until the prebuilt images are published, build them first: `docker build` as in [RESULTS.md](RESULTS.md#rerun-any-of-it)) builds the project at a pinned commit, generates its own data, runs the work on the GPU and on the
engine's own CPU path, and checks that the answers are the same:

```bash
docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:iceberg demo   # compaction + CDC deletes, Iceberg tables
docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:paimon  demo   # primary-key compaction
docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:spark   demo   # a UDF RAPIDS declines, on the GPU
docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:flink   demo   # Flink SQL operators on the GPU
docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:trino   demo   # TPC-H through Trino's Iceberg connector
```

Each prints its timings and ends with `same answers: yes`. `bench` instead of `demo` runs the full workload
behind the [results](RESULTS.md); on AWS it is one command per instance ([bench/AWS.md](bench/AWS.md)).

## On AWS: faster, and cheaper per run

One GPU instance against the same engine on a CPU instance (a 32-vCPU Xeon 6 of similar price; for JVector the
fastest of AMD Zen 4, Graviton4 and Sapphire Rapids running JVector main), AWS on-demand prices (eu-north-1,
December 2026). Same data, same answers. Cost per run is price times time, so the GPU instance, dearer per hour,
is cheaper per run whenever it is fast enough; where it is not, the table says so.

| Engine | Workload | GPU instance | GPU | Xeon 6 `m8id.8xlarge` | Faster | Cost per run |
|---|---|---|---|---|---|---|
| Iceberg | TPC-DS SF100 `store_sales` (282M rows), sorted compaction | L40S `g6e.4xlarge` | 26-28 s | 77-83 s | **3.0x** | **51-53% lower** |
| Iceberg | same table, CDC equality deletes to deletion vectors | L40S `g6e.4xlarge` | 0.48 s | 76.5 s | **160x** | **99% lower** |
| Spark | 10M MovieLens pairs, a UDF RAPIDS cannot compile | L4 `g6.2xlarge` | 43.1 s | 129.1 s | **3.0x** | **85% lower** |
| Trino | TPC-H SF10 over Iceberg, q1 q3 q6 q12 q14 | L4 `g6.2xlarge` | 0.05-0.17 s | 0.21-0.76 s | **3.8-6.6x** | **88-93% lower** |
| Flink | SQL, nearest of 20 depots over 20M points | L4 `g6.2xlarge` | 16.0 s | 30.2 s | **1.9x** | **77% lower** |
| Paimon | primary-key compaction, 50M keys x 4 rounds | L4 `g6.2xlarge` | 7.05 s | 7.30 s | 1.0x | **57% lower** |
| JVector | vector index builds, 1M to 1B vectors | L40S `g6e.4xlarge` / `.8xlarge` | | fastest CPU | **2.0-5.2x** | **14-65% lower** on 5 of 7; 16-20% higher on 2 |

An A10G (`g5.2xlarge`, $1.21/h) gives the same picture a little slower and dearer than the L4: Spark 2.5x and 78%
lower cost per run, Trino 3.1-5.9x and 82-91%, Flink 1.6x and 65%, Paimon 0.9x and 39% (every answer equal; all
rows in [results/summary.md](results/summary.md)).

On the L4 host itself, against the engine's own CPU path on its 8 vCPUs: Spark 3.7x (and 6.6x over RAPIDS, which
sends the UDF back to the CPU), Flink 5.4x, Paimon 3.1x over 8 writers. The L4 rows ran in us-east-1, priced there
($0.98/h), because eu-north-1 had no GPU capacity that day; the other rows are eu-north-1.

<picture>
  <source srcset="docs/img/aws-speedup-dark.svg" media="(prefers-color-scheme: dark)">
  <img src="docs/img/aws-speedup.svg" alt="Speed-up of one GPU instance over the engine on a Xeon 6 m8id.8xlarge, per engine and workload">
</picture>

<picture>
  <source srcset="docs/img/aws-cost-dark.svg" media="(prefers-color-scheme: dark)">
  <img src="docs/img/aws-cost.svg" alt="Percent lower cost per run on the GPU instance than on the CPU instance, at on-demand prices">
</picture>

| Instance | What | $/h |
|---|---|---|
| `g6e.4xlarge` | 1x NVIDIA L40S 48 GB, 16 vCPUs | 3.19 |
| `g5.4xlarge` | 1x NVIDIA A10G 24 GB, 16 vCPUs | 1.72 |
| `g6.4xlarge` | 1x NVIDIA L4 24 GB, 16 vCPUs | 1.40 |
| `g6.2xlarge` | 1x NVIDIA L4 24 GB, 8 vCPUs, 32 GB (us-east-1) | 0.98 |
| `m8id.8xlarge` | Intel Xeon 6, 32 vCPUs (the CPU baseline) | 2.22 |

Every run, per engine and instance: [RESULTS.md](RESULTS.md) and [results/](results/). Run it yourself, one
command per instance: [bench/AWS.md](bench/AWS.md).

## Use it in your own application

[use/](use/README.md) has one page per engine: install, the one setting or line that turns it on, how to check it
really runs on the GPU, what stays on the CPU, and how to size it, all as run on AWS.

## The projects

| Engine | What runs on the GPU | Plugs in through | Upstream | Repository |
|---|---|---|---|---|
| Apache Iceberg | merge-on-read scans, compaction, CDC delete conversion, GDPR erasure | Spark read and rewrite providers; or a CLI | [#18897](https://github.com/apache/iceberg/pull/18897), [#18898](https://github.com/apache/iceberg/pull/18898) open | [jitIceberg](https://github.com/beestream-ai/jitIceberg), [jitIceberg-maint](https://github.com/beestream-ai/jitIceberg-maint) |
| Apache Paimon | primary-key compaction | `CompactRewriterFactory` (Paimon 2.1) | [#11209](https://github.com/apache/paimon/pull/11209) merged, [#11211](https://github.com/apache/paimon/pull/11211) open | [jitPaimon](https://github.com/beestream-ai/jitPaimon) |
| Apache Spark | JVM UDFs the RAPIDS Accelerator declines | the RAPIDS UDF fallback | fork; PR to come | [spark-jitudf](https://github.com/beestream-ai/spark-jitudf), [cudf-spark](https://github.com/beestream-ai/cudf-spark) |
| Apache Flink | batch SQL operators, from plain SQL | a planner accelerator SPI | fork; FLIP to file | [flink-jitsql](https://github.com/beestream-ai/flink-jitsql), [flink](https://github.com/beestream-ai/flink/tree/gpu-offload) |
| Trino | filtered aggregations and joins over Iceberg | connector `applyFilter/Projection/Aggregation/Join` | [#32190](https://github.com/trinodb/trino/pull/32190), [#32191](https://github.com/trinodb/trino/pull/32191) open | [jitTrino](https://github.com/beestream-ai/jitTrino) |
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
([cuDF](https://github.com/rapidsai/cudf), [cuVS](https://github.com/rapidsai/cuvs)). Related:
[Xolve](https://github.com/paulk-asert/xolve), a JVM-native composable execution engine that runs on TornadoVM,
and [jitJVector](https://github.com/beestream-ai/jitJVector), GPU-built JVector indexes. [beestream.ai](https://beestream.ai)

Apache-2.0.
