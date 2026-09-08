#!/bin/bash
set -euo pipefail

bash /opt/cluster/scripts/configure-node.sh fe \
    /opt/starrocks/fe/conf/fe.conf /etc/starrocks/fe.conf
mkdir -p /opt/starrocks/fe/meta /opt/starrocks/fe/log

# JAVA_HOME is supplied by the selected official image. The helper is only
# needed for the first join. Existing members must use their saved peer list
# (which uses IP addresses) and must be able to restart without fe1 online.
if [[ "${FE_ROLE:-MASTER}" == FOLLOWER && ! -f /opt/starrocks/fe/meta/image/VERSION ]]; then
    : "${FE_MASTER_HOST:?FE_MASTER_HOST is required for followers}"
    echo "Waiting for helper FE at $FE_MASTER_HOST..."
    deadline=$((SECONDS + 180))
    until nc -z -w 2 "$FE_MASTER_HOST" 9010; do
        if (( SECONDS >= deadline )); then
            echo "Timed out waiting for helper FE" >&2
            exit 1
        fi
        sleep 2
    done
    exec /opt/starrocks/fe/bin/start_fe.sh --helper "$FE_MASTER_HOST:9010"
fi

exec /opt/starrocks/fe/bin/start_fe.sh
