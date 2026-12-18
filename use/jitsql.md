# jitSQL: SQL over Parquet on the GPU, or on the CPU with the same kernels

**What you get:** a columnar SQL engine in Java that compiles each query plan into kernels: GPU kernels through
TornadoVM, or Vector API code on the CPU. Answers are exact (decimals as scaled 64-bit integers). On AWS, TPC-H's
22 queries at SF10 take 0.24 s on one L40S and 0.33 s on one L4 with the tables held on the GPU (31.8 s for Spark with the RAPIDS Accelerator on
the same L4), against 0.90 s for
jitSQL's CPU kernels on a 32-vCPU Xeon 6; every answer equal to DuckDB's ([RESULTS.md](../RESULTS.md#jitsql-aws)).

**What you change:** nothing in your data. Point it at Parquet files, or hand it a plan from Calcite, Flink or
Spark through its integrations.

Project: [jitSQL](https://github.com/beestream-ai/jitSQL).

## Install

JDK 22 or newer (the bench uses 25), Maven, and for the GPU modes the TornadoVM 8.2.0 **`jdk22plus`** CUDA SDK; for
`device` mode also libcudf 26.08 (see [what every machine needs](README.md#what-every-machine-needs)):

```bash
git clone https://github.com/beestream-ai/jitSQL && cd jitSQL
mvn -q package -DskipTests -pl jitsql-bench -am     # jitsql-bench/target/lib holds the class path
```

## Turn it on

The mode is one flag, `--mode`: `resident` (tables decoded once and kept on the GPU), `streamed` (host decode,
copies overlapped with kernels), `device` (libcudf decodes on the GPU), `cpu` (from files) or `cpu_resident`.

```bash
# GPU: under TornadoVM's argument file, with a device-memory budget
java @$TORNADOVM_HOME/tornado-argfile -Xmx16g -Dtornado.device.memory=20GB --add-modules jdk.incubator.vector \
    -cp "jitsql-bench/target/jitsql-bench-0.1.0-SNAPSHOT.jar:jitsql-bench/target/lib/*" ai.beestream.jitsql.bench.Bench \
    --query 1 --sf 10 --data /data/tpch/sf10 --answers /data/answers/sf10 --mode resident --warmup 2 --runs 5

# CPU: no GPU, no SDK; until beestream-ai/jitSQL#3 is merged, add TornadoVM's API jar to the class path
java -Xmx16g --add-modules jdk.incubator.vector \
    -cp "jitsql-bench/target/jitsql-bench-0.1.0-SNAPSHOT.jar:jitsql-bench/target/lib/*:/path/to/tornado-api-8.2.0.jar" \
    ai.beestream.jitsql.bench.Bench --query 1 --sf 10 --data /data/tpch/sf10 --answers /data/answers/sf10 --mode cpu
```

From your own code, the plan API takes a catalog of Parquet tables and a plan; jitSQL's README shows both
("From SQL", "From a plan") and the Calcite, Flink, Spark, Kylin and Arrow integrations.

## How to check it runs on the GPU

Each run prints one JSON line with `"mode"`, the time split into `decode_ms`, `h2d_ms`, `kernel_ms` and `d2h_ms`,
and `"check"`: `match` when `--answers` holds the expected CSV (the bench writes DuckDB's). The first run logs
`jitSQL: kernels compiled N`; a non-zero `kernel_ms` with `--mode resident` means the kernels ran on the device.

## What stays on the CPU

- Parquet decoding in `resident` (once, at load) and `streamed` (every run) modes; only `device` mode decodes on
  the GPU, and it reads decimals stored as `DOUBLE` only (jitSQL's README, Limits).
- The host work after the aggregate (sorting and limiting the final rows).
- Plans or types the engine does not support yet: see jitSQL's "Supported operators" and "Limits".

## Sizing

- `resident` holds the decoded tables on the GPU: TPC-H SF10 fits a 24 GB L4; SF100 needs an 80 GB-class GPU.
- From files, the host's cores do the decoding: on an 8-vCPU GPU host, decoding dominates and a 32-vCPU CPU
  instance runs the same 22 queries faster. Pick `resident` for repeated queries over the same tables, and a host
  with enough cores for one-off scans of cold files.
- Run one query per JVM, or give `-XX:MaxDirectMemorySize` room: each prepared query keeps its pinned buffers.
