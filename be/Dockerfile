FROM ubuntu:24.04

ARG STARROCKS_VERSION=4.1.0
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN apt-get update && apt-get install -y \
    ca-certificates \
    curl \
    netcat-openbsd \
    mysql-client \
    openjdk-17-jdk-headless \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt

# Extract only the backend; streaming avoids storing the multi-GB archive.
RUN mkdir -p /opt/starrocks && \
    curl --fail --silent --show-error --location \
      "https://releases.starrocks.io/starrocks/StarRocks-${STARROCKS_VERSION}-ubuntu-amd64.tar.gz" | \
    tar -xz --strip-components=1 -C /opt/starrocks \
      "StarRocks-${STARROCKS_VERSION}-ubuntu-amd64/be"

WORKDIR /opt/starrocks

RUN mkdir -p /opt/starrocks/be/storage
RUN mkdir -p /opt/starrocks/be/conf

COPY config/be.conf /opt/starrocks/be/conf/be.conf
COPY be/start-be.sh /opt/starrocks/start-be.sh
RUN chmod +x /opt/starrocks/start-be.sh

EXPOSE 9060 8040 9050 8060

CMD ["/opt/starrocks/start-be.sh"]
