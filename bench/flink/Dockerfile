# flink-jitsql: Flink SQL operators on the GPU, from plain SQL, through the planner accelerator SPI (Flink fork).
#   docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:flink demo
ARG BASE=ghcr.io/beestream-ai/beestream-demo:base
FROM ${BASE}
ARG FLINK_FORK_COMMIT=bd8d40fc36bf
ARG JITSQL_COMMIT=d3826c7fafc5
ENV JITSQL_ROOT=/opt/flink-jitsql FLINK_SRC=/opt/flink RAPIDS_HOME=/opt/cudf
# the fork's two changed modules (the SPI), installed into the local Maven repository
RUN git clone -q --filter=blob:none --branch gpu-offload https://github.com/beestream-ai/flink $FLINK_SRC \
    && cd $FLINK_SRC && git checkout -q ${FLINK_FORK_COMMIT} \
    && ./mvnw -q -B install -DskipTests -Dfast -Drat.skip=true -Dspotless.check.skip=true \
         -pl flink-table/flink-table-common,flink-table/flink-table-runtime -am \
    && rm -rf $FLINK_SRC/*/target $FLINK_SRC/*/*/target
RUN git clone -q https://github.com/beestream-ai/flink-jitsql $JITSQL_ROOT && cd $JITSQL_ROOT && git checkout -q ${JITSQL_COMMIT} \
    && mvn -q -B install -DskipTests -Dtornado.version=8.2.0-jdk21 -Dtornadovm.version=8.2.0-jdk21 \
    && mvn -q -B -pl flink-jitsql-bench dependency:build-classpath \
         -Dmdep.outputFile=$JITSQL_ROOT/flink-jitsql-bench/target/.runtime-classpath -Dmdep.includeScope=runtime
COPY run.sh /opt/beestream/run.sh
ENTRYPOINT ["bash", "/opt/beestream/run.sh"]
CMD ["demo"]
