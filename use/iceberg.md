# Apache Iceberg: table maintenance on a GPU

**What you get:** compaction (bin-pack or sorted), equality deletes turned into deletion vectors, GDPR erasure and
column statistics, on your existing tables, each as one Iceberg commit. On AWS: sorted compaction of TPC-DS SF100
`store_sales` 3x faster at half the cost of Spark on a Xeon 6, and CDC equality deletes removed in 0.48 s against
77 s ([RESULTS.md](../RESULTS.md#apache-iceberg-aws)).

**What you change:** nothing in the tables or the jobs that write them. Maintenance runs beside them, against the
same catalog, and a commit that conflicts with a concurrent writer fails jitmaint's commit, never the writer's.

Project: [jitIceberg-maint](https://github.com/beestream-ai/jitIceberg-maint) (CLI and engine).

## Install

On a GPU host (see [what every machine needs](README.md#what-every-machine-needs)):

```bash
git clone --recurse-submodules https://github.com/beestream-ai/jitIceberg-maint && cd jitIceberg-maint
docker build -f docker/Dockerfile -t jitmaint .        # CLI + engine + TornadoVM 8.2.0 + libcudf
# or without Docker: JDK 21, TORNADOVM_HOME=<TornadoVM 8.2.0 jdk21 CUDA SDK>, libcudf on LD_LIBRARY_PATH
./gradlew :cli:installDist && export PATH=$PWD/cli/build/install/cli/bin:$PATH
```

## Use it

Start with the two commands that change nothing:

```bash
jitmaint qualify  --table-path /data/wh/db/events                               # GPU, driver, libcudf, table support
jitmaint estimate --catalog glue --warehouse s3://bucket/wh --table db.events   # time and $ against Spark on CPU
```

Then the ones that commit, with `--verify` while you build trust (it reads the table back with Iceberg's own reader):

```bash
jitmaint compact --catalog glue --warehouse s3://bucket/wh --table db.events --verify            # bin-pack
jitmaint compact --catalog rest --uri https://catalog.example.com --table db.events --sorted     # sort order
jitmaint convert --catalog rest --uri https://catalog.example.com --table db.cdc_orders          # eq deletes -> DVs
jitmaint erase   --table-path /data/wh/db/customers --column customer_id --keys to-erase.txt     # GDPR
```

Point it at a Glue or REST catalog, or at a table path (`jitmaint help` lists every option). Schedule it the way you schedule maintenance today (cron,
Airflow, an EventBridge rule); AWS specifics (IAM, Glue, scheduling) are in the project's `docs/DEPLOY-AWS.md`.

**IBM watsonx.data.** watsonx.data publishes its Iceberg tables through a REST catalog, the Metadata Service
(MDS), so jitmaint can maintain them from any GPU host without installing anything in watsonx.data. Its token and
bucket keys come from environment variables:

```bash
export JITMAINT_CATALOG_TOKEN=... JITMAINT_S3_ACCESS_KEY_ID=... JITMAINT_S3_SECRET_ACCESS_KEY=...
jitmaint compact --catalog rest --uri https://<mds-host>/mds/iceberg --warehouse <catalog-name> \
  --catalog-file watsonx-data.properties --table sales.orders --verify
```

The project's `docs/DEPLOY-WATSONX.md` covers endpoints, tokens, TLS, scheduling and checking the result from
Presto.

From Java, the same engine as a library:

```java
try (DeviceMergeOnReadScan scan = DeviceMergeOnReadScan.of(table)) {
    scan.convertEqualityDeletes();     // one commit, no data file rewritten
    scan.rewriteDataFiles();           // compaction, one commit
}
```

Inside Spark 4.2: with the two hooks proposed in [apache/iceberg#18897](https://github.com/apache/iceberg/pull/18897)
and the engine's `spark-submit-gpu` bundle, `CALL system.rewrite_data_files(...)` runs on the GPU unchanged.

## Check it ran on the GPU

`qualify` checks the GPU, driver and libcudf before anything runs. `--verify` reads the committed table back on the
CPU with Iceberg's own reader. The bench image's `demo` (`jitmaint quickstart`) runs convert, compact and erase on a
generated 16M-row warehouse and verifies each step.

## What stays on the CPU

Tables with types other than int, bigint, float, double, date, timestamp, string and decimal up to 18 digits are
refused by `compact` (use Spark's `rewrite_data_files`); so are tables whose partition spec evolved. Conversion
without a GPU runs a CPU twin of the same algorithm. Tables larger than GPU memory are streamed batch by batch.

## Sizing

Compaction streams, so GPU memory bounds the batch, not the table. The measured AWS instance was one L40S
(`g6e.4xlarge`, $3.19/h) against a Xeon 6 `m8id.8xlarge` ($2.22/h).
