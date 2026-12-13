# Trino: a GPU catalog over your Iceberg tables

**What you get:** a second catalog, `jit`, over the same Iceberg tables as your `iceberg` catalog. Aggregations,
filters and joins it can answer exactly run on the GPU; everything else is Trino's own Iceberg connector. On AWS,
TPC-H SF10 over Iceberg: q1, q3, q6, q12 and q14 3.8-6.6x faster than the Iceberg connector on a 32-vCPU Xeon 6, at
88-93% lower cost per query, from one L4; answers equal ([RESULTS.md](../RESULTS.md#trino-aws)).

**What you change:** one catalog file, and the queries that should use it name `jit` instead of `iceberg`. The
`iceberg` catalog stays, unchanged, beside it.

Project: [jitTrino](https://github.com/beestream-ai/jitTrino). Upstream: the hook in
[trinodb/trino#32190](https://github.com/trinodb/trino/pull/32190), the connector in
[#32191](https://github.com/trinodb/trino/pull/32191).

## Install

Trino 484 on JDK 25, the TornadoVM 8.2.0 **`jdk22plus`** CUDA SDK, libcudf 26.08
(see [what every machine needs](README.md#what-every-machine-needs)):

```bash
git clone https://github.com/beestream-ai/jitTrino && cd jitTrino
export JITTRINO_TORNADOVM_HOME=/path/to/tornadovm-8.2.0-jdk22plus-cuda
source scripts/cudf-env.sh                     # libcudf into ~/.jittrino/cudf, on LD_LIBRARY_PATH
(cd engine && mvn -q package -Dtornadovm.version=8.2.0-jdk22plus)
(cd plugin && mvn -q package)
DEVICE_MEMORY=20GB scripts/deploy.sh /path/to/trino-server-484 /path/to/warehouse
```

`deploy.sh` installs into an existing Trino 484 server:
- `plugin/jit/`: the Iceberg plugin's jars plus `trino-jit-*.jar`;
- `lib/`: `trino-jit-engine-*.jar` (a plugin class loader cannot see TornadoVM, so the engine sits on the server's
  class path; with [#32190](https://github.com/trinodb/trino/pull/32190)'s `plugin.shared-packages` it can ship in
  the plugin instead);
- `etc/jvm.config`: TornadoVM's argument file and `-Dtornado.device.memory`;
- `etc/catalog/jit.properties`: your `iceberg` catalog's properties with `connector.name=jit` and `jit.warehouse`;
- and restarts the server with libcudf on `LD_LIBRARY_PATH`.

No Trino yet? `scripts/setup-trino.sh ~/jittrino-env 24G` downloads Trino 484 and configures a single-node server
with `tpch` and `iceberg` catalogs.

## Use it

```sql
SELECT returnflag, linestatus, sum(quantity), avg(extendedprice), count(*)
FROM jit.tpch.lineitem WHERE shipdate <= DATE '1998-09-02'
GROUP BY returnflag, linestatus;          -- on the GPU
```

## Check it ran on the GPU

`EXPLAIN` on the `jit` catalog: a pushed-down query is a table scan of a `JitTableHandle` whose `aggregation` is set.
When a query runs at the Iceberg connector's speed, the server log (`node/var/log/server.log`) says why
(`stays with Iceberg: ...`). The project's `bench/compare.sh` runs a file of queries on both catalogs and checks
the rows are the same.

## What stays on the CPU

Group keys other than INT, BIGINT, DATE and strings of up to 8 bytes; values other than DOUBLE (DECIMAL columns are
not taken); more than one range predicate per column. The warehouse must be on the server's local file system, and
it is measured single-node.

## Sizing

Two limits, and both matter:

- **GPU:** `DEVICE_MEMORY` (`-Dtornado.device.memory`) is what the engine may use on the GPU; leave the rest of
  the card for cuDF's working memory (the bench uses 80% of the card).
- **Host:** the engine mirrors on the host, in JVM direct memory, about what it holds on the GPU. Direct memory is
  capped by `-XX:MaxDirectMemorySize`, by default the heap size. Keep `DEVICE_MEMORY` well below that cap. On one
  L40S with a 36 GB heap and 35 GB of device memory, SF30 after SF10 in the same server failed q12 with
  `Cannot reserve ... bytes of direct buffer memory`; on an A10G (24 GB card, about 19 GB of device memory) the same sequence passed.
  A fix in jitTrino is in progress.

SF10 runs on a 32 GB host; SF30 needs 64 GB. At SF30 the join in q3 is slower than the Iceberg connector.
