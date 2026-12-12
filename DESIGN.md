# Design

## One layer, many engines

Every project follows the same shape:

1. **The engine decides.** The engine's planner or maintenance procedure produces the work (a scan, a compaction,
   a UDF call, an aggregate) and offers it through its extension point ([SPIS.md](SPIS.md)).
2. **The provider checks.** The beestream provider accepts only work it can do with the engine's exact semantics:
   the types, nulls, sort orders, merge engines and functions it covers. Anything else is declined with a reason
   the engine can log or show in `EXPLAIN`.
3. **The device runs.** Accepted work runs as GPU kernels: plain Java compiled to CUDA at run time by
   [TornadoVM](https://github.com/beehive-lab/TornadoVM), and NVIDIA [cuDF](https://github.com/rapidsai/cudf) /
   [cuVS](https://github.com/rapidsai/cuvs) for Parquet decode and encode, joins, sorts, group-by and vector
   graphs.
4. **The engine commits.** Results come back in the engine's own format, and the engine does the commit,
   validation and everything after it (Iceberg snapshots, Paimon compaction results, Trino pages, Spark columns).

## Exact, or handed back

The rule that makes this safe to drop in: a GPU result must be the engine's result. Each project has a
**CPU twin**, the same algorithm on the CPU, and checks the device against it and against the engine's own
reader in its tests and benchmarks (row counts, checksums of numeric columns, query answers). Where floating-point
order can differ (sums in a different order), the projects state the tolerance (for example 1e-9 relative in
jitTrino). Where the device can't be exact, it declines.

## Why the JVM, why TornadoVM

- **No second runtime.** Kernels are Java methods; the engine stays a set of JVM jars with no C++ build matrix and
  no JNI-heavy data path. Profilers, debuggers and the JVM's memory accounting keep working.
- **JIT, not a fixed kernel library.** TornadoVM compiles the kernel for the query's shape (columns, predicates,
  group keys) at run time and caches it; cuDF covers the operators that are best as library calls.
- **Portable beyond NVIDIA.** TornadoVM also targets OpenCL, SPIR-V and Metal; the measured paths here use CUDA
  and cuDF, so NVIDIA GPUs are the supported target today.

## Memory and batching

Data larger than device memory is processed in batches from host memory (Iceberg: 8M rows by default; JVector:
overlapping cuVS batches). Each project caps its device memory (`tornado.device.memory`) and keeps resident
columns only where queries repeat (Trino).

## Per engine

- **Iceberg:** merge-on-read applied on the device for position deletes, deletion vectors and equality deletes;
  compaction writes Parquet through cuDF; CDC equality deletes become deletion vectors without rewriting data.
- **Paimon:** the merge of sorted runs for the deduplicate engine runs on the device; Paimon's writers and commit
  are unchanged.
- **Spark:** a declined UDF's bytecode becomes a kernel over the cuDF columns RAPIDS already holds, so no batch
  leaves the GPU.
- **Flink:** the planner offers subtrees of a batch plan; the provider generates kernels for the query's
  expressions and uses cuDF for sorts.
- **Trino:** pushed-down aggregations become one split answered from device-resident columns; joins with a unique
  side run on the device.
- **Fluss:** Arrow batches of a tiering round are encoded to ZSTD Parquet by cuDF.

## Related work

- The NVIDIA RAPIDS Accelerator for Apache Spark (Spark SQL on GPUs); spark-jitudf extends it.
- Velox / Gluten and DataFusion: native execution engines under JVM engines.
- [Xolve](https://github.com/paulk-asert/xolve): a JVM-native, Velox-style shared execution layer on Arrow, with
  GPU kernels through TornadoVM, under Spark, Flink, Beam and others.
- Sirius (GPU SQL over DuckDB), cuVS-Lucene (GPU vector indexes for Lucene).
