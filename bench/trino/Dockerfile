# jitTrino: Trino's Iceberg connector with filtered aggregations and joins answered on the GPU.
#   docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:trino demo
ARG BASE=ghcr.io/beestream-ai/beestream-demo:base
FROM ${BASE}
ARG JITTRINO_COMMIT=731720a23196
ENV JAVA_HOME=/opt/jdk-25 TORNADOVM_HOME=/opt/tornadovm-jdk22plus TORNADO_SDK=/opt/tornadovm-jdk22plus \
    JITTRINO=/opt/jittrino
RUN git clone -q https://github.com/beestream-ai/jitTrino $JITTRINO && cd $JITTRINO && git checkout -q ${JITTRINO_COMMIT} \
    && (cd engine && mvn -q -B package -DskipTests -Dtornadovm.version=8.2.0-jdk22plus) \
    && (cd plugin && mvn -q -B package -DskipTests) \
    && ls engine/target/trino-jit-engine-*.jar plugin/target/trino-jit-*.jar
# Trino 484 and its JDBC driver, configured for one node (heap set at run time)
RUN cd $JITTRINO && JITTRINO_JAVA_HOME=$JAVA_HOME scripts/setup-trino.sh $JITTRINO/env 24G >/dev/null \
    && ls $JITTRINO/env/trino-server-484/bin/launcher $JITTRINO/env/trino-jdbc-484.jar
COPY tpch /opt/beestream/tpch
COPY run.sh /opt/beestream/run.sh
ENTRYPOINT ["bash", "/opt/beestream/run.sh"]
CMD ["demo"]
