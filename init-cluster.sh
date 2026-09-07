#!/bin/bash
set -euo pipefail

echo "Waiting for FE nodes to start..."
sleep 30

echo "Adding follower FE nodes to the cluster..."
docker exec starrocks-fe1 mysql -h 127.0.0.1 -P 9030 -u root -e "ALTER SYSTEM ADD FOLLOWER 'fe2:9010';"
docker exec starrocks-fe1 mysql -h 127.0.0.1 -P 9030 -u root -e "ALTER SYSTEM ADD FOLLOWER 'fe3:9010';"

echo "Waiting for follower FEs to sync..."
sleep 20

echo "Adding BE nodes to the cluster..."
docker exec starrocks-fe1 mysql -h 127.0.0.1 -P 9030 -u root -e "ALTER SYSTEM ADD BACKEND '172.30.0.20:9050';"
docker exec starrocks-fe1 mysql -h 127.0.0.1 -P 9030 -u root -e "ALTER SYSTEM ADD BACKEND '172.30.0.21:9050';"
docker exec starrocks-fe1 mysql -h 127.0.0.1 -P 9030 -u root -e "ALTER SYSTEM ADD BACKEND '172.30.0.22:9050';"

echo "Checking cluster status..."
docker exec starrocks-fe1 mysql -h 127.0.0.1 -P 9030 -u root -e "SHOW FRONTENDS;"
docker exec starrocks-fe1 mysql -h 127.0.0.1 -P 9030 -u root -e "SHOW BACKENDS;"

echo "Cluster initialization complete!"
