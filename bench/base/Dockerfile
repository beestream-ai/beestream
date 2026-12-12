# The shared base of every beestream image: CUDA 13, JDK 21 and 25, the TornadoVM 8.2.0 SDKs (CUDA backend, with
# the cuDF tasks), NVIDIA libcudf 26.08 from NVIDIA's wheels, Maven and Python. The GPU and its driver come from the
# host (driver 580 or newer, for CUDA 13).
#   docker build -t ghcr.io/beestream-ai/beestream-demo:base bench/base
FROM nvidia/cuda:13.0.3-devel-ubuntu24.04
ARG TORNADOVM_VERSION=8.2.0
ARG CUDF_VERSION=26.8.1
ARG JDK25_URL=https://api.adoptium.net/v3/binary/latest/25/ga/linux/x64/jdk/hotspot/normal/eclipse
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        openjdk-21-jdk-headless maven git curl ca-certificates python3 python3-pip python3-numpy unzip procps \
    && rm -rf /var/lib/apt/lists/*
# JDK 25 (Trino needs it), beside the JDK 21 the other engines use
RUN mkdir -p /opt/jdk-25 && curl -fsSL "$JDK25_URL" | tar -xz --strip-components=1 -C /opt/jdk-25
ENV JAVA21_HOME=/usr/lib/jvm/java-21-openjdk-amd64 JAVA25_HOME=/opt/jdk-25 \
    JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
# TornadoVM SDKs: jdk21 for Iceberg, Paimon, Spark and Flink; jdk22plus for Trino (JDK 25)
RUN cd /opt \
    && for v in jdk21 jdk22plus; do \
         mkdir -p /tmp/tvm-$v \
         && curl -fsSL "https://github.com/beehive-lab/TornadoVM/releases/download/v${TORNADOVM_VERSION}/tornadovm-${TORNADOVM_VERSION}-${v}-cuda-linux-amd64.tar.gz" | tar -xz -C /tmp/tvm-$v \
         && mv /tmp/tvm-$v/* /opt/tornadovm-${v} && rmdir /tmp/tvm-$v; done \
    && ls /opt/tornadovm-jdk21/share/java/tornado /opt/tornadovm-jdk22plus/share/java/tornado >/dev/null \
    && JAVA_HOME=$JAVA21_HOME TORNADOVM_HOME=/opt/tornadovm-jdk21 /opt/tornadovm-jdk21/bin/tornado --generate-argfile \
    && JAVA_HOME=$JAVA25_HOME TORNADOVM_HOME=/opt/tornadovm-jdk22plus /opt/tornadovm-jdk22plus/bin/tornado --generate-argfile \
    && mkdir -p /opt/tornadovm-jdk21/var /opt/tornadovm-jdk22plus/var \
    && chmod 1777 /opt/tornadovm-jdk21/var /opt/tornadovm-jdk22plus/var
ENV TORNADOVM_HOME=/opt/tornadovm-jdk21 TORNADO_SDK=/opt/tornadovm-jdk21 CUDA_PATH=/usr/local/cuda
# libcudf (CUDA 13) from NVIDIA's wheels, unpacked: no Python environment needed at run time
RUN python3 -m pip download --quiet --timeout 120 --retries 8 --only-binary=:all: --extra-index-url https://pypi.nvidia.com \
        -d /tmp/wheels "libcudf-cu13==${CUDF_VERSION}" \
    && mkdir -p /opt/cudf && for w in /tmp/wheels/*.whl; do python3 -m zipfile -e "$w" /opt/cudf; done \
    && rm -rf /tmp/wheels \
    && find /opt/cudf -name '*.so*' -printf '%h\n' | sort -u | paste -sd: > /opt/cudf/ld_library_path
ENV CUDF_LD_FILE=/opt/cudf/ld_library_path
COPY common.sh /opt/beestream/common.sh
WORKDIR /work
