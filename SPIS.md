# Extension points, engine by engine

Every integration plugs into an extension point the engine owns. Where none existed, we proposed one that is
device-neutral: it names no GPU, no TornadoVM and no CUDA, so any accelerator (or a faster CPU path) can use it.
The rule is the same everywhere: **the engine's exact answer, or a hand-back to the engine's own path with the
reason.**

## Apache Iceberg

| | |
|---|---|
| Repository | [jitIceberg](https://github.com/beestream-ai/jitIceberg) (engine), [jitIceberg-maint](https://github.com/beestream-ai/jitIceberg-maint) (CLI, image) |
| Library entry | `DeviceMergeOnReadScan` (and its CPU twin `CpuMergeOnReadScan`): scans with deletes applied, `rewriteDataFiles`, `convertEqualityDeletes`, `deleteKeys`, NDV statistics. Public Iceberg APIs only. |
| Spark hook (proposed) | `PartitionReaderFactoryProvider` (`spark.sql.iceberg.partition-reader-factory-provider`) and `FileRewriteRunnerProvider`, so `CALL system.rewrite_data_files` and merge-on-read reads can be served by another implementation |
| Upstream | [apache/iceberg#18897](https://github.com/apache/iceberg/pull/18897) (the providers, open), [#18898](https://github.com/apache/iceberg/pull/18898) (the `iceberg-tornadovm` module, open) |
| Hands back | types, sort orders and spec evolution the device path does not cover; every rewrite is one Iceberg commit validated against the snapshot it planned |
| No hook needed | the `jitmaint` CLI calls the library directly on any Iceberg v2/v3 table |

## Apache Paimon

| | |
|---|---|
| Repository | [jitPaimon](https://github.com/beestream-ai/jitPaimon) |
| Hook | `CompactRewriterFactory`, installed with `TableWrite.withCompactRewriterFactory` (from [#9762](https://github.com/apache/paimon/pull/9762), released in Paimon 2.1.0) |
| Upstream | [#11209](https://github.com/apache/paimon/pull/11209) exposes the default rewriter's writer factory (**merged**); [#11211](https://github.com/apache/paimon/pull/11211) adds a `paimon-gpu` module (open) |
| Runs on the GPU | primary-key compaction for the deduplicate merge engine, Parquet, INT/BIGINT keys |
| Hands back | other merge engines, other formats and key types: Paimon's own rewriter runs them |

## Apache Spark (with the RAPIDS Accelerator)

| | |
|---|---|
| Repository | [spark-jitudf](https://github.com/beestream-ai/spark-jitudf), the RAPIDS fork [cudf-spark](https://github.com/beestream-ai/cudf-spark) (branch `feature/tornadovm-udf-fallback`) |
| Hook | the RAPIDS UDF compiler reports why it declined a UDF and lets another provider try; `spark.rapids.sql.tornadovm.enabled=true`; `TornadoUdfProvider.decisions()` lists each UDF compiled or refused, and why |
| Upstream | not yet proposed to NVIDIA/spark-rapids |
| Runs on the GPU | JVM UDFs (loops included), as TornadoVM kernels over the cuDF buffers RAPIDS already holds |
| Hands back | UDFs that can't compile to a kernel (I/O, unsupported calls) keep RAPIDS' CPU fallback |

## Apache Flink

| | |
|---|---|
| Repository | [flink-jitsql](https://github.com/beestream-ai/flink-jitsql), the Flink fork [flink](https://github.com/beestream-ai/flink/tree/gpu-offload) (branch `gpu-offload`) |
| Hook | a device-neutral accelerator SPI in the Table API planner and runtime, found through `ServiceLoader`; `EXPLAIN` shows the per-subtree decision, metrics report `AcceleratorDeclineReason` |
| Upstream | a FLIP is to be filed |
| Runs on the GPU | bounded batch operators (filters, projections, aggregates, `ORDER BY` through cuDF) from plain SQL |
| Hands back | every subtree the provider declines, with its reason |

## Trino

| | |
|---|---|
| Repository | [jitTrino](https://github.com/beestream-ai/jitTrino) |
| Hook | a `jit` connector built from Trino's own Iceberg connector, taking `applyFilter`, `applyProjection`, `applyAggregation` and `applyJoin`; plus a plugin class-path hook |
| Upstream | [trinodb/trino#32190](https://github.com/trinodb/trino/pull/32190) (class-path hook, open), [#32191](https://github.com/trinodb/trino/pull/32191) (the connector, open) |
| Runs on the GPU | filtered aggregations (`sum`, `avg`, `count`, `min`, `max`, up to four group keys) and inner joins on one integer equality |
| Hands back | everything else is the Iceberg connector's own code: other queries, writes, time travel, tables with delete files |

## Apache Fluss

| | |
|---|---|
| Hook (proposed) | `LakeTieringFactory#supportsRecordBatchWrite` so any lake format can take Arrow batches ([#5223](https://github.com/apache/fluss/pull/5223)), and a pluggable Arrow file writer for append-only tables ([#5226](https://github.com/apache/fluss/issues/5226)) |
| Evidence | [discussion #5227](https://github.com/apache/fluss/discussions/5227): where a tiering round spends its time, and a cuDF writer experiment |
| Runs on the GPU | the Parquet encode and compression of a tiering round (experiment) |
| Hands back | no GPU dependency in Fluss: the writer is an implementation of a device-neutral hook |
