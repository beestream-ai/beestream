# Apache Flink: SQL operators on a GPU

**What you get:** in batch Flink SQL, projections and filters with enough arithmetic per row are compiled to CUDA
kernels from the SQL itself, and grouped aggregates, joins and sorts can be served by cuDF. On AWS, nearest of 20
depots over 20M points: 16.0 s on one L4 against 86 s for Flink on the same host and 30.2 s on a 32-vCPU Xeon 6
(1.9x faster, 77% lower cost per run); answers within 1e-9 relative ([RESULTS.md](../RESULTS.md#apache-flink-aws)).

**What you change:** cluster configuration, never the query. The query author writes ordinary SQL (with `NOT NULL`
on the columns an offloaded expression reads); the operator sets the switches.

Project: [flink-jitsql](https://github.com/beestream-ai/flink-jitsql) on the Flink fork's accelerator SPI
(branch `gpu-offload` of [beestream-ai/flink](https://github.com/beestream-ai/flink)); its `DEPLOYMENT.md` has the
full detail.

## Install

JDK **21** exactly, the TornadoVM 8.2.0 `jdk21` CUDA SDK, libcudf 26.08
(see [what every machine needs](README.md#what-every-machine-needs)).

1. **Flink with the SPI.** The SPI is in no Flink release. Build the fork, including its planner: the planner holds
   the rewrite that offers SQL to the GPU, and without it Flink's own planner runs everything on the CPU with the
   right answer ([flink-jitsql#1](https://github.com/beestream-ai/flink-jitsql/pull/1)).
   ```bash
   git clone --branch gpu-offload https://github.com/beestream-ai/flink && cd flink
   ./mvnw install -DskipTests -Dfast \
       -pl flink-table/flink-table-common,flink-table/flink-table-runtime,flink-table/flink-table-api-java,flink-table/flink-table-planner,flink-table/flink-table-planner-loader -am
   ```
   For a cluster, build the whole distribution from the same branch (`flink-dist`) and deploy it as you deploy Flink.
2. **The provider.**
   ```bash
   git clone https://github.com/beestream-ai/flink-jitsql && cd flink-jitsql
   mvn install -DskipTests -Dtornado.version=8.2.0-jdk21 -Dtornadovm.version=8.2.0-jdk21
   TORNADOVM_HOME=/path/to/tornadovm-8.2.0-jdk21-cuda flink-jitsql-plugin/scripts/gpu-cluster-setup.sh $FLINK_HOME
   ```
   The script copies the provider jar into `lib/`, appends TornadoVM's JVM flags to `conf/config.yaml` for all
   three JVMs (client, JobManager, TaskManager), installs `flink-sql-parquet`, and sizes off-heap memory and the GPU
   resource. Re-run it after every distribution build.

## Use it

In `conf/config.yaml` (deployment settings, never in the query):

```yaml
table.exec.accelerator.enabled: true
# device SIN/COS/LN may differ from java.lang.Math in the last bit; allow it for projections whose values do not
# reach a filter, join, grouping or sort (which rows a query returns never depends on it)
table.exec.accelerator.approximate-projections: true
# raise with the job's parallelism, or subtasks above 1 are declined
table.exec.accelerator.max-parallelism: 8
```

## Check it ran on the GPU

`EXPLAIN` shows the planner's decision per subtree: `GPU  subtree 0: ...` or `CPU  ...` with the reason under it.
The TaskManager's own decision per subtask is the `AcceleratorDeclineReason` metric (`ACCELERATED`, `NO_PROVIDER`,
...). `scripts/run-sql-demos.sh check` runs ten operator shapes both ways and compares rows; with
[flink-jitsql#1](https://github.com/beestream-ai/flink-jitsql/pull/1) it also fails when none was offloaded. `-Dtornado.printKernel=true` prints the CUDA generated from your SQL.

## What stays on the CPU

Streaming (batch only), nullable expression inputs, strings, decimals and structs in a kernel, and any operator
shape the planner declines; all decided while planning. Flink 2.3's default shuffle join (`BatchExecAdaptiveJoin`)
is not offloaded: set `table.optimizer.adaptive-broadcast-join.strategy: NONE` for joins to be considered.

## Sizing

TornadoVM's arrays count against the TaskManager's direct-memory limit, which Flink derives from
`taskmanager.memory.task.off-heap.size` (zero by default); raise it, and the process size with it. A TaskManager
that fails this check says so only in its `.out` file: the symptom is a cluster with no workers. A query is worth
offloading when its arithmetic dominates reading the input: in the project's own measurement one haversine per row
gave 1.15x and twenty gave 13x.
