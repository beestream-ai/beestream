# jitPaimon: Apache Paimon primary-key compaction on the GPU.
#   docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:paimon demo
ARG BASE=ghcr.io/beestream-ai/beestream-demo:base
FROM ${BASE}
ARG JITPAIMON_COMMIT=d2e272af3d75
RUN git clone -q https://github.com/beestream-ai/jitPaimon /opt/jitpaimon \
    && cd /opt/jitpaimon && git checkout -q ${JITPAIMON_COMMIT} \
    && mvn -q -B package -DskipTests -Dtornadovm.version=8.2.0-jdk21 \
    && test -s target/classpath.txt \
    && rm -rf /root/.m2/repository/org/apache/hadoop/*/*/*-sources.jar
COPY run.sh /opt/beestream/run.sh
ENTRYPOINT ["bash", "/opt/beestream/run.sh"]
CMD ["demo"]
