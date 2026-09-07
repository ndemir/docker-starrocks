#!/bin/bash
set -euo pipefail

# Wait for FE to be ready
echo "Waiting for FE nodes to be ready..."
sleep 20

# Create log directory if it doesn't exist
mkdir -p /opt/starrocks/be/log

# Set JAVA_HOME 
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64

# Start BE 
exec /opt/starrocks/be/bin/start_be.sh
