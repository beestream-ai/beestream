# Verify a GPU result and estimate what it costs

If you have only a laptop, [recompute the cost cases](#what-would-it-cost) from this repository's CSVs with Python 3. If you have access to an NVIDIA GPU, reproduce the checks below using synthetic input on local disk. They do not need an AWS account or production data.

| Question | What to inspect | Observed in the local test |
|---|---|---|
| Did Spark execute a UDF on the GPU? | [Plan checks and executor counters](spark-checks.txt) | 27 checks passed. The executor counted 18 batches and 800,000 rows across the tests. |
| Did Iceberg keep the correct rows? | [Reader and stored-row checks](iceberg-quickstart.txt) | After erasing 10,000 keys from a 16 million row table, 15,990,000 rows remained. No erased key was read or found in the active data files. |

The local checks ran from source on Linux with an RTX 4090, driver 610.57.04, OpenJDK 21.0.2 and [TornadoVM 8.2.0 for JDK 21 and CUDA](https://github.com/beehive-lab/TornadoVM/releases/tag/v8.2.0). The logs retain the application checks and omit framework logging and machine-specific paths. The timing comparison at the end uses separate, previously recorded cloud runs.

## Spark with RAPIDS

A GPU project operator can still contain a UDF that uses the CPU bridge. Check the result, plan **and** executor counters. In the mixed test one projection contains a native expression, two compiled numeric UDFs and a string UDF that stays on the CPU. All four columns matched Spark on every row.

This example needs the [Beestream fork of the RAPIDS Accelerator](https://github.com/beestream-ai/cudf-spark/tree/5beb1047fe53cd2947aac7dff8afc49f16ff17df). Its optional bridge passes eligible JVM UDFs to [spark-jitudf](https://github.com/beestream-ai/spark-jitudf/tree/246902d1cc456b24db43841cf4e87bb68c1c6fed). TornadoVM compiles the numeric work and binds the cuDF device buffers. The property `spark.rapids.sql.tornadovm.enabled` belongs to the fork. The test toggles it internally.

Start in an empty working directory with Git, curl, Maven, JDK 21, a CUDA driver and [Spark 4.0.4 for Scala 2.13](https://archive.apache.org/dist/spark/spark-4.0.4/). Set `JAVA_HOME`, `SPARK_HOME` and `TORNADO_SDK` to the JDK, Spark distribution and unpacked SDK. Put the JDK on `PATH`. The release JAR is about 1 GB and building the patch downloads additional dependencies.

```bash
git clone https://github.com/beestream-ai/spark-jitudf
cd spark-jitudf
git checkout 246902d1cc456b24db43841cf4e87bb68c1c6fed
mkdir -p third_party
curl -fL -o third_party/rapids-4-spark_2.13-26.08.1.jar \
  https://repo.maven.apache.org/maven2/com/nvidia/rapids-4-spark_2.13/26.08.1/rapids-4-spark_2.13-26.08.1.jar
git clone --filter=blob:none --branch feature/tornadovm-udf-fallback \
  https://github.com/beestream-ai/cudf-spark third_party/cudf-spark
git -C third_party/cudf-spark checkout 5beb1047fe53cd2947aac7dff8afc49f16ff17df
RAPIDS_BASE=1253310626da939c5924017d1c21e94d0932e0c1 ./scripts/build-rapids-patch.sh
mvn -B -ntp package -Dtornadovm.version=8.2.0-jdk21
BENCH_EXTRA_OPTS=-Dtornado.spark.metrics=true \
  ./scripts/run-spark.sh ai.beestream.jitudf.bench.IntegrationTest
```

Check for `CHECKS: 27, FAILURES: 0` and a nonzero executor batch count. The count includes work across multiple jobs. It is not a count of unique input records. See [how to try a different UDF](../spark.md).

## Iceberg maintenance

The [maintenance CLI](https://github.com/beestream-ai/jitIceberg-maint/tree/32bd101e4c104d52e09bee7bc78ff663b55f3c64) includes the [engine](https://github.com/beestream-ai/jitIceberg/tree/159965b581b57236d7da87657dd0a61c21adec20) as a submodule. The GPU operations here require its TornadoVM module. Use the SDK and JDK above with CUDA 13 and libcudf 26.8.1 on the library path. The [container recipe](https://github.com/beestream-ai/jitIceberg-maint/blob/32bd101e4c104d52e09bee7bc78ff663b55f3c64/docker/Dockerfile) shows how to install the libraries.

Run from a fresh directory. The quickstart creates, rewrites and expires snapshots in its own synthetic warehouse. The commands below allocate a new directory each time.

```bash
git clone https://github.com/beestream-ai/jitIceberg-maint
cd jitIceberg-maint
git checkout 32bd101e4c104d52e09bee7bc78ff663b55f3c64
git submodule update --init --recursive
export TORNADOVM_HOME="$TORNADO_SDK"
"$TORNADOVM_HOME/bin/tornado" --generate-argfile
./gradlew --no-daemon :cli:installDist -x test
warehouse=$(mktemp -d)
cli/build/install/cli/bin/jitmaint quickstart --warehouse "$warehouse"
```

Look for five successful verifications. The first converts one equality-delete file to eight deletion vectors. Three compactions check counts and checksums on separate tables. The final operation erases 10,000 keys from a fourth input layout. The checks describe the test table and its active files. They make no claims about external backups. See the [Iceberg deployment guide](../iceberg.md).

## What would it cost?

From the root of this repository, run the standard-library [calculator](cost.py). It reads the checked-in results, rejects missing or mismatched runs and makes no network requests.

```bash
python3 use/first-run/cost.py spark
python3 use/first-run/cost.py position
python3 use/first-run/cost.py position --extra-gpu-seconds 30
python3 use/first-run/cost.py vector --cpu-hour 2.20 --gpu-hour 3.20
python3 -B -m unittest discover -s use/first-run
```

| Case | Fastest CPU | Slowest GPU | CPU compute | GPU compute | GPU break-even time |
|---|---:|---:|---:|---:|---:|
| [Spark MovieLens, 9,998,000 pairs](../../results/spark) | 129.135 s | 43.122 s | $0.07956 | $0.01171 | 292.864 s |
| [Iceberg sorted compaction](../../results/iceberg), position deletes | 77.421 s | 25.952 s | $0.04770 | $0.02297 | 53.881 s |
| Iceberg, deletion vectors | 81.537 s | 27.591 s | $0.05024 | $0.02443 | 56.746 s |
| Iceberg, equality deletes | 82.562 s | 27.038 s | $0.05087 | $0.02394 | 57.459 s |

The comparison uses the [project's historical rates](../../bench/summarize.py) and [measurement notes](../../RESULTS.md). The CPU host is an m8id.8xlarge at $2.218/hour. The Spark GPU host is a g6.2xlarge at $0.978/hour and the Iceberg GPU host a g6e.4xlarge at $3.187/hour. The Spark CSVs contain three runs per arm and the Iceberg CSVs two. The Spark case compares the CPU host with the GPU path on a different instance. It does not isolate the effect of one compiler change.

**Break-even seconds = CPU seconds × CPU hourly rate ÷ GPU hourly rate.** For the position-delete case that leaves about 28 seconds beyond the recorded GPU work. Add 30 seconds of billed GPU setup and the estimate moves from 51.8% lower to 3.8% higher than CPU. Substitute your own rates and overhead. These estimates exclude storage, network, minimum billing and unrelated idle time.
