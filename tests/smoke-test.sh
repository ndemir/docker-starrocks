#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

if (( $# > 1 )) || [[ -n "${1:-}" && "$1" != --restart ]]; then
    echo "Usage: $0 [--restart]" >&2
    exit 1
fi

./init-cluster.sh
# Existing members must not be registered a second time.
./init-cluster.sh

sql() {
    docker compose exec -T fe1 mysql --connect-timeout=3 \
        -h 127.0.0.1 -P 9030 -u root --batch --raw -N -e "$1"
}
version=$(docker compose config --images | awk -F: '/starrocks\/fe-ubuntu:/ { print $NF; exit }')
actual=$(sql 'SELECT current_version();')
if [[ "$actual" != "$version" && "$actual" != "$version-"* ]]; then
    echo "Expected StarRocks $version, got $actual" >&2
    exit 1
fi

database="starrocks_smoke_${$}_${RANDOM}"
sql "CREATE DATABASE $database;"
trap 'sql "DROP DATABASE $database;" >/dev/null || true' EXIT
sql "CREATE TABLE $database.events (user_id BIGINT, event_type VARCHAR(50))
    DUPLICATE KEY(user_id) DISTRIBUTED BY HASH(user_id) BUCKETS 1
    PROPERTIES ('replication_num' = '3');"
sql "INSERT INTO $database.events VALUES (1, 'view'), (2, 'click');"
if [[ "${1:-}" == --restart ]]; then
    # Optional: recreate the cluster without removing its named volumes.
    docker compose down
    docker compose up -d
    ./init-cluster.sh
fi
result=$(sql "SELECT COUNT(*), SUM(user_id) FROM $database.events;")
[[ "$result" == $'2\t3' ]]
echo "StarRocks $actual: initialization, repeat initialization, and three-replica write/read passed."
