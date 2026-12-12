# flink-jitsql: Flink SQL operators on the GPU, from plain SQL, through the planner accelerator SPI (Flink fork).
#   docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:flink demo
ARG BASE=ghcr.io/beestream-ai/beestream-demo:base
FROM ${BASE}
ARG FLINK_FORK_COMMIT=bd8d40fc36bf
ARG JITSQL_COMMIT=d3826c7fafc5
ENV JITSQL_ROOT=/opt/flink-jitsql FLINK_SRC=/opt/flink RAPIDS_HOME=/opt/cudf
# the fork's changed modules (the SPI, the runtime operator, and the planner rewrite), into the local Maven repository
# The fork's planner holds the rewrite that offers SQL to the accelerator (GpuOffloadProcessor); without it the stock
# planner from Maven Central is used, nothing is offloaded, and the GPU arm silently measures the CPU.
RUN git clone -q --filter=blob:none --branch gpu-offload https://github.com/beestream-ai/flink $FLINK_SRC \
    && cd $FLINK_SRC && git checkout -q ${FLINK_FORK_COMMIT} \
    && ./mvnw -q -B install -DskipTests -Dfast -Drat.skip=true -Dspotless.check.skip=true \
         -pl flink-table/flink-table-common,flink-table/flink-table-runtime,flink-table/flink-table-api-java,flink-table/flink-table-planner,flink-table/flink-table-planner-loader -am \
    && rm -rf $FLINK_SRC/*/target $FLINK_SRC/*/*/target
# The nearest-depot example leaves table.exec.accelerator.approximate-projections to the cluster's config.yaml (the
# demos set it there); run in-process, it has no config.yaml, so the bench passes the same operator policy as a JVM
# property. Without it the projection (device SIN/COS) is refused and the "GPU" arm runs on the CPU.
RUN git clone -q https://github.com/beestream-ai/flink-jitsql $JITSQL_ROOT && cd $JITSQL_ROOT && git checkout -q ${JITSQL_COMMIT} \
    && sed -i 's|\.setString("table.exec.accelerator.enabled", Boolean.toString(accelerate));|.setString("table.exec.accelerator.enabled", Boolean.toString(accelerate)); tableEnv.getConfig().getConfiguration().setString("table.exec.accelerator.approximate-projections", System.getProperty("approximate.projections", "false"));|' \
         flink-jitsql-bench/src/main/java/ai/beestream/flink/jitsql/bench/HaversineSQLExample.java \
    && grep -q 'approximate.projections' flink-jitsql-bench/src/main/java/ai/beestream/flink/jitsql/bench/HaversineSQLExample.java \
    && mvn -q -B install -DskipTests -Dspotless.check.skip=true -Dtornado.version=8.2.0-jdk21 -Dtornadovm.version=8.2.0-jdk21 \
    && mvn -q -B -pl flink-jitsql-bench dependency:build-classpath \
         -Dmdep.outputFile=$JITSQL_ROOT/flink-jitsql-bench/target/.runtime-classpath -Dmdep.includeScope=runtime
COPY run.sh /opt/beestream/run.sh
ENTRYPOINT ["bash", "/opt/beestream/run.sh"]
CMD ["demo"]
