#!/bin/bash
set -euo pipefail

bash /opt/cluster/scripts/configure-node.sh be \
    /opt/starrocks/be/conf/be.conf /etc/starrocks/be.conf
mkdir -p /opt/starrocks/be/storage /opt/starrocks/be/log

# JAVA_HOME and the required native libraries come from the selected image.
exec /opt/starrocks/be/bin/start_be.sh
