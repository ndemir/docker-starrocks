FROM ubuntu:24.04

RUN apt-get update && apt-get install -y \
    curl \
    wget \
    netcat-openbsd \
    mysql-client \
    openjdk-17-jdk-headless \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt

RUN wget https://releases.starrocks.io/starrocks/StarRocks-3.5.5-ubuntu-amd64.tar.gz && \
    tar -xzf StarRocks-3.5.5-ubuntu-amd64.tar.gz && \
    mv StarRocks-3.5.5-ubuntu-amd64 starrocks && \
    rm StarRocks-3.5.5-ubuntu-amd64.tar.gz

WORKDIR /opt/starrocks

RUN mkdir -p /opt/starrocks/be/storage
RUN mkdir -p /opt/starrocks/be/conf

COPY config/be.conf /opt/starrocks/be/conf/be.conf
COPY be/start-be.sh /opt/starrocks/start-be.sh
RUN chmod +x /opt/starrocks/start-be.sh

EXPOSE 9060 8040 9050 8060

CMD ["/opt/starrocks/start-be.sh"]
