#!/bin/bash
set -euo pipefail

# Wait for network to be ready
sleep 5

# Set JAVA_HOME
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64

# Create log directory if it doesn't exist
mkdir -p /opt/starrocks/fe/log

# Check if this is the first FE or a follower
if [ "${FE_ROLE:-MASTER}" = "FOLLOWER" ]; then
    : "${FE_MASTER_HOST:?FE_MASTER_HOST is required for followers}"
    # Wait for master FE to be ready
    echo "Waiting for master FE at $FE_MASTER_HOST to be ready..."
    while ! nc -z "$FE_MASTER_HOST" 9010; do
        sleep 2
    done
    sleep 10
    
    # Join the cluster as follower
    exec /opt/starrocks/fe/bin/start_fe.sh --helper "$FE_MASTER_HOST:9010"
else
    # Start as master
    echo "Starting as master FE..."
    exec /opt/starrocks/fe/bin/start_fe.sh
fi
