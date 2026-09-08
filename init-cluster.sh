#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

timeout_seconds=${INIT_TIMEOUT_SECONDS:-180}
if [[ ! "$timeout_seconds" =~ ^[1-9][0-9]*$ ]]; then
    echo "INIT_TIMEOUT_SECONDS must be a positive integer" >&2
    exit 1
fi

sql() {
    docker compose exec -T fe1 mysql --connect-timeout=3 \
        -h 127.0.0.1 -P 9030 -u root --batch --raw -e "$1"
}

wait_for() {
    local description=$1
    shift
    local deadline=$((SECONDS + timeout_seconds))
    until "$@"; do
        if (( SECONDS >= deadline )); then
            echo "Timed out waiting for $description" >&2
            return 1
        fi
        sleep 2
    done
}

ready() { sql 'SELECT 1;' >/dev/null 2>&1; }

has_node() {
    local host=$1 port=$2 port_column=$3
    awk -F '\t' -v host="$host" -v port="$port" -v port_column="$port_column" '
        NR == 1 { for (i = 1; i <= NF; i++) column[$i] = i; next }
        {
            host_column = column["IP"] ? column["IP"] : column["Host"]
            if (host_column && column[port_column] &&
                $host_column == host && $(column[port_column]) == port) found = 1
        }
        END { exit !found }
    '
}

all_alive() {
    local statement=$1
    sql "$statement" | awk -F '\t' '
        NR == 1 { for (i = 1; i <= NF; i++) if ($i == "Alive") alive_column = i; next }
        NF { count++; if (alive_column && $alive_column == "true") alive++ }
        END { exit !(count == 3 && alive == 3) }
    '
}

echo "Waiting for the first frontend to accept SQL..."
wait_for 'frontend SQL readiness' ready

frontends=$(sql 'SHOW FRONTENDS;')
for host in 172.30.0.11 172.30.0.12; do
    if ! has_node "$host" 9010 EditLogPort <<< "$frontends"; then
        sql "ALTER SYSTEM ADD FOLLOWER '$host:9010';"
    fi
done

backends=$(sql 'SHOW BACKENDS;')
for host in 172.30.0.20 172.30.0.21 172.30.0.22; do
    if ! has_node "$host" 9050 HeartbeatPort <<< "$backends"; then
        sql "ALTER SYSTEM ADD BACKEND '$host:9050';"
    fi
done

echo "Waiting for all six nodes to become alive..."
wait_for 'three live frontends' all_alive 'SHOW FRONTENDS;'
wait_for 'three live backends' all_alive 'SHOW BACKENDS;'
sql 'SHOW FRONTENDS;'
sql 'SHOW BACKENDS;'
echo "Cluster initialization complete!"
