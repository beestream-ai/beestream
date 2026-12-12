# spark-jitudf: Spark JVM UDFs that the RAPIDS Accelerator declines, compiled to GPU kernels through TornadoVM.
#   docker run --rm --gpus all ghcr.io/beestream-ai/beestream-demo:spark demo
ARG BASE=ghcr.io/beestream-ai/beestream-demo:base
FROM ${BASE}
ARG JITUDF_COMMIT=33e0a41c4bbb
ARG RAPIDS_FORK_COMMIT=5beb1047fe53
ARG RAPIDS_BASE=1253310626da
ENV ROOT=/opt/spark-jitudf TP=/opt/spark-jitudf/third_party \
    SPARK_HOME=/opt/spark-jitudf/third_party/spark-4.0.4-bin-hadoop3 RAPIDS_BASE=${RAPIDS_BASE}
RUN git clone -q https://github.com/beestream-ai/spark-jitudf $ROOT && cd $ROOT && git checkout -q ${JITUDF_COMMIT} \
    && mkdir -p $TP \
    && curl -fsSL https://archive.apache.org/dist/spark/spark-4.0.4/spark-4.0.4-bin-hadoop3.tgz | tar -xz -C $TP \
    && curl -fsSL -o $TP/rapids-4-spark_2.13-26.08.1.jar \
         https://repo1.maven.org/maven2/com/nvidia/rapids-4-spark_2.13/26.08.1/rapids-4-spark_2.13-26.08.1.jar
# the RAPIDS fork (history without blobs, so the patch script can diff against its branch point), its two changed
# modules built, and their classes laid into the released RAPIDS jar
RUN git clone -q --filter=blob:none --branch feature/tornadovm-udf-fallback https://github.com/beestream-ai/cudf-spark $TP/cudf-spark \
    && cd $TP/cudf-spark && git checkout -q ${RAPIDS_FORK_COMMIT} \
    && cd $ROOT && ./scripts/build-rapids-patch.sh \
    && rm -rf $TP/cudf-spark/scala2.13/*/target/*.jar /root/.m2/repository/com/nvidia/spark-rapids-jni
RUN cd $ROOT && mvn -q -B package -Dtornadovm.version=8.2.0-jdk21 \
    && ls spark-jitudf-plugin/target/*-with-deps.jar spark-jitudf-bench/target/*.jar
COPY run.sh /opt/beestream/run.sh
ENTRYPOINT ["bash", "/opt/beestream/run.sh"]
CMD ["demo"]
