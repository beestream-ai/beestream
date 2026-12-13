# Apache Paimon: primary-key compaction on a GPU

**What you get:** the merge step of a primary-key table's compaction on the GPU: read, sort by key and sequence,
keep the last row per key, write Parquet. Paimon still decides what to compact, when, and commits it. On AWS, 50M
keys in 4 rounds: one L4 GPU writer 7.05 s against Paimon's 8 writers on the same host 21.8 s, as fast as 16 writers
on a 32-vCPU Xeon 6 at 57% lower cost per run; same table digest every time
([RESULTS.md](../RESULTS.md#apache-paimon-aws)).

**What you change:** one line on the table write. The hook is Paimon 2.1's `CompactRewriterFactory`
([apache/paimon#9762](https://github.com/apache/paimon/pull/9762)); Paimon itself needs no change. A `paimon-gpu`
module for Paimon itself is proposed in [apache/paimon#11211](https://github.com/apache/paimon/pull/11211).

Project: [jitPaimon](https://github.com/beestream-ai/jitPaimon).

## Install

JDK 21, the TornadoVM 8.2.0 `jdk21` CUDA SDK, libcudf 26.08 (see [what every machine needs](README.md#what-every-machine-needs)):

```bash
git clone https://github.com/beestream-ai/jitPaimon && cd jitPaimon
mvn -q package -DskipTests -Dtornadovm.version=8.2.0-jdk21     # the jar in target/, its dependencies in target/classpath.txt
```

Put the jar from `target/` (and what `target/classpath.txt` lists, if your application does not already have it) on
your application's classpath next to Paimon 2.1, and start the JVM with
TornadoVM's flags and libcudf:

```bash
export LD_LIBRARY_PATH=$(cat /opt/cudf/ld_library_path):$LD_LIBRARY_PATH     # libcudf's directories
java @$TORNADOVM_HOME/tornado-argfile -cp app.jar:<jitPaimon jar>:... your.Main
```

## Use it

```java
try (GpuCompactRewriterFactory gpu = new GpuCompactRewriterFactory(table)) {
    write.withCompactRewriterFactory(gpu);       // the one line
    write.compact(partition, bucket, true);      // or let Paimon's own compaction trigger as it does now
}
```

In a Flink or Spark job that writes Paimon, install the factory where the job builds its `TableWrite`.

## Check it ran on the GPU

The project's `scripts/verify.sh` compacts two copies of a table, one with Paimon's rewriter and one with jitPaimon,
and requires the same rows (count and digest) and the same data-file metadata after every step; point it at a copy
of your own table before switching a production writer. The bench image's `demo` does the same on generated data
and prints each arm's time and table digest.

## What stays on the CPU

Anything outside: the deduplicate merge engine; INT/BIGINT keys; INT, BIGINT, DOUBLE, DATE and STRING values;
Parquet (zstd, snappy or none); local files; no `sequence.field`, `ignore-delete`, record expiry, deletion vectors,
lookup changelog or file index. Also any compaction that does not fit on the GPU, whose files' schemas differ, or
whose result fails its consistency checks. Those go to Paimon's own rewriter, unchanged.

## Sizing

Measured on one L4 (8 vCPUs, 32 GB host): 50M keys x 4 rounds into 32 buckets. The L40S was faster (6.4 s) but
dearer per run; the L4 gave the lowest cost.
