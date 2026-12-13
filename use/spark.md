# Apache Spark: the UDFs RAPIDS sends back to the CPU

**What you get:** with the RAPIDS Accelerator, a Scala or Java UDF it cannot translate (loops, branches,
`java.lang.Math`, helper methods) normally drags the query back to the CPU row by row. spark-jitudf compiles such a
UDF to a GPU kernel instead, so the plan stays on the GPU. On AWS, 10M MovieLens 25M similarity pairs: 42.9 s on one
L4, against 285 s for RAPIDS with the UDF on the CPU and 157 s for plain Spark on the same host, and 129 s on a
32-vCPU Xeon 6 (3.0x faster, 85% lower cost per run); rankings equal ([RESULTS.md](../RESULTS.md#apache-spark-aws)).

**What you change:** one setting. It is off by default, and nothing changes until it is set:

```properties
spark.rapids.sql.tornadovm.enabled=true
```

Your UDFs and SQL stay as they are; RAPIDS keeps everything it already handles.

Project: [spark-jitudf](https://github.com/beestream-ai/spark-jitudf), with the RAPIDS fork
[beestream-ai/cudf-spark](https://github.com/beestream-ai/cudf-spark) (branch `feature/tornadovm-udf-fallback`),
which makes the UDF compiler say why it declined a UDF and lets something else try.

## Install

Spark 4.0.4 (Scala 2.13, the stock binary distribution), JDK 21, the TornadoVM 8.2.0 `jdk21` CUDA SDK
(see [what every machine needs](README.md#what-every-machine-needs)):

```bash
git clone https://github.com/beestream-ai/spark-jitudf && cd spark-jitudf
export JAVA_HOME=/path/to/jdk-21 TORNADO_SDK=/path/to/tornadovm-8.2.0-jdk21-cuda SPARK_HOME=/path/to/spark-4.0.4-bin-hadoop3
mkdir -p third_party
curl -L -o third_party/rapids-4-spark_2.13-26.08.1.jar \
  https://repo1.maven.org/maven2/com/nvidia/rapids-4-spark_2.13/26.08.1/rapids-4-spark_2.13-26.08.1.jar
git clone --branch feature/tornadovm-udf-fallback https://github.com/beestream-ai/cudf-spark third_party/cudf-spark
./scripts/build-rapids-patch.sh          # the fork's classes into the released RAPIDS jar
mvn package -Dtornadovm.version=8.2.0-jdk21
./scripts/run-spark.sh ai.beestream.jitudf.bench.IntegrationTest     # must end: CHECKS: 27, FAILURES: 0
```

`scripts/run-spark.sh` is the reference for submitting your own job: it assembles the classpath (the patched
RAPIDS jar and the plugin's `spark-jitudf-plugin/target/*-with-deps.jar`) and TornadoVM's JVM flags. Copy what it
passes to `spark-submit`, and swap in your application jar and main class.

## Use it

```java
spark.conf().set("spark.rapids.sql.tornadovm.enabled", "true");
spark.udf().register("score", new MyUdf(), DataTypes.DoubleType);
spark.sql("SELECT id, score(a, b) FROM t");      // compiled to a kernel, the plan stays on the GPU
TornadoUdfProvider.decisions();                  // what was compiled, what was refused, and why
```

## Check it ran on the GPU

`TornadoUdfProvider.decisions()` lists every UDF with its outcome; a refusal names the construct (`LOOP`,
`UNSUPPORTED_MATH`, `OBJECT_ACCESS`, ...). `PlanDump` (`./scripts/run-spark.sh ai.beestream.jitudf.bench.PlanDump`)
prints the executed plan, where the UDF appears as a GPU operator. If the integration test fails, run
`RapidsSmokeTest` first: it separates "RAPIDS is not working here" from "the integration is not working here".

## What stays on the CPU

Nulls, structs, strings, decimals, and anything with state, exceptions or allocation are refused while planning,
so the query keeps the path it already had. Fixed-width numeric columns and arrays of them are taken. Once a plan
holds a kernel, a failure during execution fails the task: refusal is at planning time, not run time.

## Sizing

Measured in Spark `local` mode on one GPU; cluster and multi-GPU runs are not yet measured. The workload is
`SEEDS x POOL` movie pairs over the full Tag Genome; the bench defaults are 2,000 x 5,000.
