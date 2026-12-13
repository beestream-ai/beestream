# How it compares, and what it supports

beestream is built on NVIDIA RAPIDS (cuDF) and TornadoVM, and complements the other accelerators rather than
replacing them: it takes the work they leave on the CPU. Status as of December 2026; each claim links to its source.

## Other accelerators

| Project | What it accelerates | Table maintenance | Use it when |
|---|---|---|---|
| [NVIDIA cuDF plugin for Apache Spark](https://github.com/NVIDIA/cudf-spark) (RAPIDS Accelerator) | Spark SQL and DataFrame operators on the GPU; reads and writes Parquet, Delta, Iceberg (Iceberg marked experimental) | not offered | your Spark SQL is relational. beestream adds the UDFs its compiler declines ([spark.md](use/spark.md)) |
| [Apache Gluten](https://github.com/apache/gluten) with Velox's cuDF backend | Spark SQL on Velox, C++; GPU backend experimental | not offered | you run Spark SQL on Velox |
| [Apache DataFusion Comet](https://github.com/apache/datafusion-comet) | Spark SQL natively on CPU (Rust); writes Iceberg natively | Iceberg compaction on CPU | you want faster Spark on CPUs only. It is the CPU control any GPU compaction claim should beat |
| [Sirius](https://github.com/sirius-db/sirius) | DuckDB queries on the GPU (cuDF), a DuckDB extension | not offered | you query with DuckDB |
| Starburst Torin | Trino queries on the GPU (cuDF); closed source, Starburst Enterprise | not offered | you run Starburst Enterprise. jitTrino is the open route for Trino ([trino.md](use/trino.md)) |
| Managed maintenance: AWS S3 Tables, Glue table optimizers, Databricks predictive optimization, Snowflake, Onehouse | scheduling and running compaction for you, on CPUs | yes, priced per GB or per compute hour | you want maintenance as a managed service. beestream is an executor such schedulers could run on a GPU |

What none of these do, and beestream does: run Iceberg and Paimon table maintenance (sorted compaction, CDC
equality deletes to deletion vectors, primary-key merges) on a GPU, and compile JVM code (Spark UDFs, Flink SQL
expressions) to GPU kernels inside the engines people already run.

## What each engine supports

| Engine | Version | On the GPU | Handed back to the engine (and why) | Not supported |
|---|---|---|---|---|
| Apache Iceberg | Spark 3.5/4.2 path, CLI, Java library | compaction (bin-pack, sorted), equality deletes to deletion vectors or position deletes, GDPR erasure, Theta statistics | types beyond int, bigint, float, double, date, timestamp, string, decimal(18); evolved partition specs | format v1 |
| Apache Paimon | 2.1 (`CompactRewriterFactory`) | full and partial compaction of primary-key tables, deduplicate merge engine | other merge engines, `sequence.field`, `ignore-delete`, deletion vectors, ORC, nullable keys, batches beyond the device plan, any writer whose options differ | append and Data Evolution tables |
| Apache Spark | 4.0.4 + RAPIDS 26.08 | UDFs over fixed-width numbers and arrays: loops, branches, `java.lang.Math` | UDFs with nulls, strings, structs, decimals, state or exceptions (refused while planning) | Spark without RAPIDS |
| Apache Flink | 2.3 fork with the accelerator SPI | batch `Calc` (projections, filters), group-by, joins, sorts over fixed-width numbers | nullable inputs, strings, decimals, shapes the planner declines | streaming |
| Trino | 484 | aggregations, filters and joins over Iceberg tables it can answer exactly | group keys beyond INT/BIGINT/DATE/8-byte strings, DECIMAL values, multi-range predicates | remote object storage (local warehouse only) |
| Apache Fluss | proposal | tiering writes (measured, not released) | | everything until the hook lands upstream |

## Honest limits

- Prototypes: tested against each engine's own answers, not production hardened.
- One GPU per job; no multi-node or multi-GPU runs yet.
- Parquet only on the GPU paths.
- Measured on AWS L4, A10G and L40S; other GPUs are untested.
- Trino's GPU budget must stay well below the JVM's direct-memory limit ([trino.md](use/trino.md#sizing)).
- Upstream: Paimon's hook is merged; the Iceberg, Trino and Fluss hooks are proposed and not merged; the Spark and
  Flink paths need forks today ([SPIS.md](SPIS.md)).
- The prebuilt images are not published yet.
