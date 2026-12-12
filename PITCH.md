# Why GPUs, why under the JVM engines, and who it is for

*The design is in [DESIGN.md](DESIGN.md), every extension point in [SPIS.md](SPIS.md), every number in
[RESULTS.md](RESULTS.md).*

## The problem

The JVM data stack runs on CPUs, and its most expensive steady-state work is CPU work that nobody watches:

- **Lakehouse maintenance.** Merge-on-read tables (Iceberg, Paimon) are cheap to write and expensive to keep:
  compaction, delete-file cleanup and CDC equality deletes run every day for every table. Managed services meter
  it separately (S3 Tables, Glue optimizers, BigLake, Databricks, Snowflake).
- **Fallbacks.** The RAPIDS Accelerator runs Spark SQL on the GPU, but a UDF it can't translate sends every batch
  back to the CPU as rows, and the job can end up slower than plain CPU Spark.
- **Ingestion into the lake.** In Fluss tiering, the Parquet writer is 52-86% of a round.
- **Interactive SQL.** Trino and Flink batch queries are scans, filters and aggregates over columnar data: the
  shape GPUs are built for.

Meanwhile the GPUs are already in the platform, for AI. Most of the JVM work can't reach them: RAPIDS covers
Spark SQL and nothing else, and the native routes (Velox through Gluten, DataFusion through JNI) bring a C++ or
Rust toolchain, a JNI boundary and a second debugger.

## The answer

Beestream puts the work on the GPU from inside each engine, through the engine's own extension point, in plain
JVM jars. The kernels are Java, JIT-compiled to CUDA by [TornadoVM](https://github.com/beehive-lab/TornadoVM),
with NVIDIA cuDF and cuVS for Parquet, joins, sorts and vector graphs. The engine keeps its planner, APIs, formats
and commits. What can't run with the engine's exact answer is handed back, with the reason.

## Who it is for

| Who | Their problem | What they get |
|---|---|---|
| Lakehouse platform teams (Iceberg, Paimon) | maintenance compute that grows with every table | compaction 3x faster at half the cost on AWS (Iceberg); Paimon's compaction on one GPU writer |
| Managed table services | a metered maintenance line | lower compute per compacted terabyte, more maintenance in the same budget |
| Spark-on-GPU users (RAPIDS) | UDFs that fall off the GPU | the UDF compiled to a GPU kernel, the stage stays on the GPU |
| Flink and Trino users | batch / interactive SQL on CPUs | plain SQL, offloaded where exact; `EXPLAIN` says what ran where |
| Fluss users | tiering rounds dominated by Parquet writes | a device-neutral writer hook (#5226), GPU writer as one implementation |
| Engine maintainers | requests for GPU support they can't carry | small, device-neutral extension points; the device code lives outside the engine |
| NVIDIA and GPU clouds | GPUs idle between AI jobs | a new JVM workload class: maintenance, ingestion, SQL under the existing engines |

## Why not just ...

- **... RAPIDS?** We build on it. RAPIDS runs Spark SQL; it does not run Iceberg or Paimon maintenance, Flink,
  Trino, or the UDFs it declines. spark-jitudf starts exactly where RAPIDS stops.
- **... Gluten / Velox?** A fair choice for Spark and Presto, with a native build matrix and a JNI boundary, and
  without Iceberg/Paimon maintenance or Flink. Beestream stays in the JVM and in each engine's own extension
  points.
- **... a bigger CPU instance?** We measured against one: on AWS the GPU instance costs 44% more per hour than a
  32-vCPU Xeon 6 and finishes Iceberg compaction 3x sooner, half the cost per run ([RESULTS.md](RESULTS.md)).

## What we ask each community

- **Iceberg:** review the two Spark providers in [#18897](https://github.com/apache/iceberg/pull/18897); the GPU
  module [#18898](https://github.com/apache/iceberg/pull/18898) can live outside if preferred.
- **Paimon:** the hook landed ([#11209](https://github.com/apache/paimon/pull/11209)); feedback on where the GPU
  module should live ([#11211](https://github.com/apache/paimon/pull/11211)).
- **Trino:** the class-path hook [#32190](https://github.com/trinodb/trino/pull/32190); the connector
  [#32191](https://github.com/trinodb/trino/pull/32191) can stay a plugin.
- **Fluss:** the record-batch capability [#5223](https://github.com/apache/fluss/pull/5223) and a pluggable
  Arrow file writer [#5226](https://github.com/apache/fluss/issues/5226).
- **Flink:** whether a device-neutral accelerator SPI in the planner is a FLIP the community wants.
- **Spark / RAPIDS:** a way for the UDF compiler to report why it declined a UDF, and let another provider try.
- **Everyone:** tell us your workload. `docker run ... bench` on your own data is the fastest way to find out.
