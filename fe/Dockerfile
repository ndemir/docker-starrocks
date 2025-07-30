FROM ubuntu:24.04

RUN apt-get update && apt-get install -y \
    curl \
    wget \
    netcat-openbsd \
    mysql-client \
    openjdk-17-jdk-headless \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt

RUN wget https://releases.starrocks.io/starrocks/StarRocks-3.4.5-ubuntu-amd64.tar.gz && \
    tar -xzf StarRocks-3.4.5-ubuntu-amd64.tar.gz && \
    mv StarRocks-3.4.5-ubuntu-amd64 starrocks && \
    rm StarRocks-3.4.5-ubuntu-amd64.tar.gz

WORKDIR /opt/starrocks

RUN mkdir -p /opt/starrocks/fe/meta
RUN mkdir -p /opt/starrocks/fe/conf

COPY config/fe.conf /opt/starrocks/fe/conf/fe.conf
COPY fe/start-fe.sh /opt/starrocks/start-fe.sh
RUN chmod +x /opt/starrocks/start-fe.sh

EXPOSE 8030 9010 9020 9030

CMD ["/opt/starrocks/start-fe.sh"]
