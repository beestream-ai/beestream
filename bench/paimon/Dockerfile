# jitPaimon: Apache Paimon primary-key compaction on the GPU.
#   docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:paimon demo
ARG BASE=ghcr.io/beestream-ai/beestream-demo:base
FROM ${BASE}
# TpchBench (TPC-H lineitem with the refresh functions) is in beestream-ai/jitPaimon#1; until it merges, the
# image builds that pull request's commit from its fork.
ARG JITPAIMON_REPO=https://github.com/foosekis4j/jitPaimon
ARG JITPAIMON_COMMIT=7392242b210f
RUN git clone -q ${JITPAIMON_REPO} /opt/jitpaimon \
    && cd /opt/jitpaimon && git checkout -q ${JITPAIMON_COMMIT} \
    && mvn -q -B package -DskipTests -Dtornadovm.version=8.2.0-jdk21 \
    && test -s target/classpath.txt \
    && rm -rf /root/.m2/repository/org/apache/hadoop/*/*/*-sources.jar
COPY run.sh /opt/beestream/run.sh
ENTRYPOINT ["bash", "/opt/beestream/run.sh"]
CMD ["demo"]
