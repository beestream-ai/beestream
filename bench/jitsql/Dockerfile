# jitSQL: a JIT-compiled columnar SQL engine in Java, on TornadoVM (GPU) and the Vector API (CPU).
#   docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:jitsql demo
ARG BASE=ghcr.io/beestream-ai/beestream-demo:base
FROM ${BASE}
ARG JITSQL_COMMIT=ccfd359e0848
ARG DUCKDB_VERSION=1.5.6
ENV JAVA_HOME=/opt/jdk-25 TORNADOVM_HOME=/opt/tornadovm-jdk22plus TORNADO_SDK=/opt/tornadovm-jdk22plus \
    JITSQL=/opt/jitsql
RUN git clone -q https://github.com/beestream-ai/jitSQL $JITSQL && cd $JITSQL && git checkout -q ${JITSQL_COMMIT} \
    && mvn -q -B package -DskipTests -pl jitsql-bench -am \
    && ls jitsql-bench/target/jitsql-bench-*.jar jitsql-bench/target/lib > /dev/null
# DuckDB: TPC-H data (dbgen, to Parquet), the answer key, and the CPU baseline over the same files
RUN python3 -m pip install --break-system-packages --quiet duckdb==${DUCKDB_VERSION} \
    && python3 -c "import duckdb; duckdb.connect().execute('INSTALL tpch')"
# Apache Spark 4.0.4 (CPU) and the RAPIDS Accelerator 26.08.1 (GPU), stock, for the Spark arms; they run on JDK 21
ARG SPARK_VERSION=4.0.4
ARG RAPIDS_VERSION=26.08.1
# (pyspark from PyPI carries the full Spark jars; archive.apache.org serves the tarball at ~200 KB/s)
ENV RAPIDS_JAR=/opt/rapids-4-spark_2.13-${RAPIDS_VERSION}.jar
RUN python3 -m pip install --break-system-packages --quiet pyspark==${SPARK_VERSION} \
    && curl -fsSL -o $RAPIDS_JAR https://repo1.maven.org/maven2/com/nvidia/rapids-4-spark_2.13/${RAPIDS_VERSION}/rapids-4-spark_2.13-${RAPIDS_VERSION}.jar \
    && python3 -c "import pyspark; print(pyspark.__version__)" && ls $RAPIDS_JAR > /dev/null
COPY export_queries.py spark_tpch.py /opt/beestream/
COPY run.sh /opt/beestream/run.sh
ENTRYPOINT ["bash", "/opt/beestream/run.sh"]
CMD ["demo"]
