# Using it in your own application

One page per engine on putting the GPU path into a real deployment: what you get, what you need, the install,
the one setting or line of code that turns it on, how to check that it really runs on the GPU, what stays on the
CPU, and how to size it. Every step on these pages is the one the AWS runs in [RESULTS.md](../RESULTS.md) used.

| Engine | You change | You keep | Page |
|---|---|---|---|
| Apache Iceberg | nothing in your tables or jobs: run `jitmaint` against the catalog, or the Spark procedure you already call | your catalog, your Spark jobs, your commits | [iceberg.md](iceberg.md) |
| Apache Paimon | one line on the table write: `withCompactRewriterFactory` | Paimon's choice of what to compact, when, and how to commit | [paimon.md](paimon.md) |
| Apache Spark | one setting: `spark.rapids.sql.tornadovm.enabled=true` | your UDFs and SQL; RAPIDS for everything it already handles | [spark.md](spark.md) |
| Apache Flink | one setting: `table.exec.accelerator.enabled: true` | your SQL; Flink's operators for everything else | [flink.md](flink.md) |
| Trino | one catalog file: `connector.name=jit` beside your Iceberg catalog | your Iceberg tables and queries | [trino.md](trino.md) |
| jitSQL | nothing in your data: point it at Parquet files, or hand it a Calcite, Flink or Spark plan | your Parquet files | [jitsql.md](jitsql.md) |
| Apache Fluss | (not yet: the hook is proposed upstream) | | [fluss.md](fluss.md) |

## The rule that holds for all of them

**Exact or hand back.** Each one decides before running whether a piece of work can run on the GPU and give the
answer the engine would give. If it cannot (a type, an operator, a size, no GPU, no driver), the engine's own path
runs it, and the reason is logged. Every AWS run compared the answers; none differed.

## What every machine needs

| | |
|---|---|
| GPU | NVIDIA, compute capability 7.0 or newer; measured on L4, A10G and L40S (24-48 GB) |
| Driver | one that supports CUDA 13 (`nvidia-smi` shows "CUDA Version: 13.x") |
| TornadoVM | 8.2.0 with the CUDA backend: the `jdk21` SDK (Iceberg, Paimon, Spark, Flink) or `jdk22plus` (Trino) |
| libcudf | RAPIDS libcudf 26.08 for CUDA 13, from NVIDIA's `libcudf-cu13` wheel |
| JDK | 21 (Iceberg, Paimon, Spark, Flink), 25 (Trino 484) |

The shortest way to all of it is the base image, which is also the reference for a bare-metal install:
[bench/base/Dockerfile](../bench/base/Dockerfile) shows each download and the two environment variables the
projects read (`TORNADOVM_HOME`, `LD_LIBRARY_PATH` with libcudf's directories).

```bash
git clone https://github.com/beestream-ai/beestream && cd beestream
docker build -t beestream-base bench/base                  # CUDA 13, JDK 21 + 25, TornadoVM 8.2.0, libcudf 26.08
docker build --build-arg BASE=beestream-base -t beestream-trino bench/trino   # or iceberg, paimon, spark, flink
docker run --rm --gpus all beestream-trino demo            # checks the GPU path end to end, answers compared
```

Use an engine image as the base of your own (`FROM beestream-trino`), or copy its Dockerfile's steps onto a host.

## Sizing: the one lesson every engine taught

TornadoVM keeps its arrays off the Java heap, in memory that counts against the JVM's **direct-memory limit**
(`-XX:MaxDirectMemorySize`, which defaults to the heap size). The GPU path holds about as much there as it puts on
the GPU. So:

- give the JVM a direct-memory limit above what the GPU path will use (Trino: above `tornado.device.memory`;
  Flink: raise `taskmanager.memory.task.off-heap.size`, which is zero by default);
- and give the host enough RAM for heap **plus** that limit.

When it is too small the failure says so: `Cannot reserve N bytes of direct buffer memory`.

## Which GPU

On every engine measured, the **L4** (`g6.*`) gave the lowest cost per run. The **L40S** (`g6e.*`) was usually the
fastest, with a 16-vCPU A10G (`g5.4xlarge`) close or ahead where the host's cores matter (Flink). Pick the L4
unless the job has a deadline. Numbers per engine and
instance: [results/summary.md](../results/summary.md).
