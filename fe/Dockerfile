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

# Extract only the frontend; streaming avoids storing the multi-GB archive.
RUN mkdir -p /opt/starrocks && \
    curl --fail --silent --show-error --location \
      "https://releases.starrocks.io/starrocks/StarRocks-${STARROCKS_VERSION}-ubuntu-amd64.tar.gz" | \
    tar -xz --strip-components=1 -C /opt/starrocks \
      "StarRocks-${STARROCKS_VERSION}-ubuntu-amd64/fe"

WORKDIR /opt/starrocks

RUN mkdir -p /opt/starrocks/fe/meta
RUN mkdir -p /opt/starrocks/fe/conf

COPY config/fe.conf /opt/starrocks/fe/conf/fe.conf
COPY fe/start-fe.sh /opt/starrocks/start-fe.sh
RUN chmod +x /opt/starrocks/start-fe.sh

EXPOSE 8030 9010 9020 9030

CMD ["/opt/starrocks/start-fe.sh"]
