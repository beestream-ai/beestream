# jitIceberg Maintenance: Apache Iceberg compaction, CDC delete conversion and GDPR erasure on the GPU.
#   docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:iceberg demo
ARG BASE=ghcr.io/beestream-ai/beestream-demo:base
FROM ${BASE}
ARG MAINT_COMMIT=5562ef2a1047
ARG SPARK_VERSION=3.5.9
ARG ICEBERG_SPARK=1.12.0
ARG DUCKDB_VERSION=1.5.6
RUN git clone -q https://github.com/beestream-ai/jitIceberg-maint /opt/maint && cd /opt/maint \
    && git checkout -q ${MAINT_COMMIT} && git submodule update -q --init --depth 1 \
    && ./gradlew --no-daemon -q :cli:installDist -x test \
    && ls cli/build/install/cli/lib/ | grep -q "^iceberg-tornadovm" \
    && rm -rf /root/.gradle/caches/build-cache-* /root/.gradle/daemon
ENV PATH=/opt/maint/cli/build/install/cli/bin:$PATH
# the Spark baseline and the TPC-DS generator, at the versions of the AWS results
RUN mkdir -p /opt/tools && cd /opt/tools \
    && (curl -fsSL https://dlcdn.apache.org/spark/spark-${SPARK_VERSION}/spark-${SPARK_VERSION}-bin-hadoop3.tgz \
        || curl -fsSL https://archive.apache.org/dist/spark/spark-${SPARK_VERSION}/spark-${SPARK_VERSION}-bin-hadoop3.tgz) | tar -xz \
    && curl -fsSLO https://repo1.maven.org/maven2/org/apache/iceberg/iceberg-spark-runtime-3.5_2.12/${ICEBERG_SPARK}/iceberg-spark-runtime-3.5_2.12-${ICEBERG_SPARK}.jar \
    && python3 -m pip install --break-system-packages --quiet duckdb==${DUCKDB_VERSION} \
    && python3 -c "import duckdb; duckdb.connect().execute('INSTALL tpcds')" \
    && cp -r /root/.duckdb /opt/duckdb-extensions && chmod -R a+rX /opt/duckdb-extensions \
    && mkdir -p /opt/bench/spark && cp -r /opt/maint/bench/* /opt/bench/ \
    && cp /opt/maint/engine/tornadovm/tpcds_partitioned_setup.py /opt/maint/engine/tornadovm/tpcds_partitioned_bench.py /opt/bench/spark/
ENV SPARK_HOME=/opt/tools/spark-${SPARK_VERSION}-bin-hadoop3 \
    ICEBERG_SPARK_JAR=/opt/tools/iceberg-spark-runtime-3.5_2.12-${ICEBERG_SPARK}.jar \
    DUCKDB_EXTENSIONS=/opt/duckdb-extensions/extensions
COPY run.sh /opt/beestream/run.sh
ENTRYPOINT ["bash", "/opt/beestream/run.sh"]
CMD ["demo"]
