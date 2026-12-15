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
COPY run.sh /opt/beestream/run.sh
ENTRYPOINT ["bash", "/opt/beestream/run.sh"]
CMD ["demo"]
