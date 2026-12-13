# Examples

The fastest way to see each one is its image (`docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:<engine>
demo`, see the [README](README.md)). This page shows what the integration looks like in your own code: in every case
the engine's API stays the same. To install and run it in your own deployment, see [use/](use/README.md).

## Apache Iceberg: compaction and CDC deletes, from Java or the CLI

```java
try (DeviceMergeOnReadScan scan = DeviceMergeOnReadScan.of(table)) {
  AggregateResult byK = scan.aggregate("k", "v1", "v2");   // GROUP BY k on the GPU, deletes applied
  scan.convertEqualityDeletes();                           // one Iceberg commit, no data rewritten
  scan.rewriteDataFiles();                                 // compaction, one Iceberg commit
}
```

```bash
jitmaint qualify  --table-path /data/wh/db/events               # can this GPU and this table run it?
jitmaint estimate --catalog glue --warehouse s3://bucket/wh --table db.events
jitmaint compact  --catalog rest --uri https://catalog.example.com --table db.events --verify
```

In Spark (with apache/iceberg#18897's providers): `CALL system.rewrite_data_files(table => 'db.events')` runs on the
GPU, unchanged. Source: [jitIceberg](https://github.com/beestream-ai/jitIceberg),
[jitIceberg-maint](https://github.com/beestream-ai/jitIceberg-maint).

## Apache Paimon: primary-key compaction

```java
try (GpuCompactRewriterFactory gpu = new GpuCompactRewriterFactory(table)) {
    write.withCompactRewriterFactory(gpu);       // Paimon 2.1's hook
    write.compact(partition, bucket, true);      // full compaction of the bucket, on the GPU
}
```

Source: [jitPaimon](https://github.com/beestream-ai/jitPaimon).

## Apache Spark: a UDF the RAPIDS Accelerator declines

```java
spark.conf().set("spark.rapids.sql.tornadovm.enabled", "true");
spark.udf().register("looped", new LoopUdf(), DataTypes.DoubleType);
spark.sql("SELECT id, looped(a, b) FROM numbers");   // compiled to a GPU kernel, stays on the GPU
TornadoUdfProvider.decisions();                      // which UDFs were compiled or refused, and why
```

Source: [spark-jitudf](https://github.com/beestream-ai/spark-jitudf).

## Apache Flink: plain SQL

```sql
SELECT id, lat, lon, 6371.0 * 2 * ASIN(SQRT(...)) AS km FROM Points WHERE ...
-- EXPLAIN shows which subtrees run on the GPU and why the rest stay on Flink's operators
```

Source: [flink-jitsql](https://github.com/beestream-ai/flink-jitsql) on the Flink fork's planner SPI.

## Trino: a catalog

```properties
# etc/catalog/jit.properties: Trino's own Iceberg connector properties, with the jit connector
connector.name=jit
jit.warehouse=/data/warehouse
```

```sql
SELECT returnflag, linestatus, sum(quantity), avg(extendedprice), count(*)
FROM jit.tpch.lineitem_sf10 WHERE shipdate <= DATE '1998-09-02'
GROUP BY returnflag, linestatus;          -- answered on the GPU; everything else is the Iceberg connector
```

Source: [jitTrino](https://github.com/beestream-ai/jitTrino).

## Apache Fluss: the tiering writer

A device-neutral hook first ([#5223](https://github.com/apache/fluss/pull/5223),
[#5226](https://github.com/apache/fluss/issues/5226)); a cuDF Parquet writer is one implementation of it. Method and
numbers: [discussion #5227](https://github.com/apache/fluss/discussions/5227).
