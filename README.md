# StarRocks 4.1.0 Docker Setup - 6-Node Cluster

Docker-based StarRocks cluster with **3 Frontend + 3 Backend nodes** for high-availability analytics.

This branch targets **StarRocks 4.1.0** on **Linux AMD64**, using Ubuntu 24.04
and OpenJDK 17. Docker Compose v2 is required. Each frontend has a 4 GiB maximum
heap; allow additional memory for three backends and the operating system.

**Known upstream limitation:** StarRocks reports an intermittent backend startup
failure in 4.1.0 container environments and recommends 4.1.1 or later. This
branch retains the requested 4.1.0 version for compatibility testing; the setup
does not fix that binary defect. See the
[4.1 release notes](https://docs.starrocks.io/releasenotes/release-4.1/).

📖 **[Complete Setup Guide & Performance Analysis](https://n.demir.io/articles/introduction-to-starrocks-database-experience-and-docker-setup/)**

*Real-world case study: 10+ minute Athena queries → 18-25 seconds • Performance vs ClickHouse, Trino, Druid • Production deployment insights from multiple consulting engagements*

## Quick Start

```bash
git clone --branch 4.1.0 https://github.com/ndemir/docker-starrocks.git
cd docker-starrocks

# Start cluster
docker compose up --build -d
./init-cluster.sh

# Connect
mysql -h 127.0.0.1 -P 9030 -u root
```

**Web UI:** http://localhost:8030

Run `SHOW FRONTENDS;` and `SHOW BACKENDS;` after initialization and verify all
six nodes report `Alive = true` and version `4.1.0`. Initialization exits with an
error if a registration command fails. Run it once for a fresh set of volumes;
ordinary container restarts preserve cluster membership.

## Existing clusters

The default Compose project name is `starrocks-4-1-0`, which creates separate
volumes from the older branches' default project. Stop any older containers
first: container names and host ports are shared. An explicit `-p` option or
`COMPOSE_PROJECT_NAME` overrides this isolation.

Switching branches is not an in-place data migration. Follow the official
[upgrade procedure](https://docs.starrocks.io/docs/deployment/manage_deployment/upgrade/) for an
existing cluster and take a backup first. Data used by 4.1 must not be reused by
the 3.4.5 or 3.5.5 branches; upstream supports downgrading 4.1 only to 4.0.6 or
later.

Frontend processes run in the foreground so container exit status reflects
process failures. StarRocks writes its logs to the persistent log volumes; use
`docker exec starrocks-fe1 tail -n 100 /opt/starrocks/fe/log/fe.out` when diagnosing
a frontend startup failure.

## Features

- **3 Frontend nodes** (query planning, metadata, web UI)
- **3 Backend nodes** (data storage, query execution)
- **High availability** with automatic failover
- **Persistent data** across container restarts
- **MySQL protocol** compatibility

## Management

```bash
# Start/stop cluster
docker compose up -d
docker compose down

# Reset (removes all data)  
docker compose down -v

# Check status
docker compose ps
docker compose logs -f
```

## Basic Usage

```sql
-- Create database and table
CREATE DATABASE demo;
USE demo;

CREATE TABLE events (
    event_time DATETIME,
    user_id BIGINT,
    event_type VARCHAR(50)
) DISTRIBUTED BY HASH(user_id) BUCKETS 8;

-- Check cluster status
SHOW FRONTENDS;
SHOW BACKENDS;
```

## Validation

Validated on Linux AMD64 with Podman on 2026-09-07: both Dockerfiles built,
all three frontends and three backends reported `Alive = true` and
`4.1.0-4ee68c0`, and a table with three replicas passed CREATE, INSERT, and SELECT.
The smoke test used temporary overrides of 512 MiB per FE heap, a 768 MiB BE
memory limit, and a 128 MiB data cache to fit the test host. The configuration
in this branch retains the larger defaults. Bash syntax, ShellCheck, Compose
configuration validation, and initialization error propagation also passed.

## Learn More

- [StarRocks Documentation](https://docs.starrocks.io/)
- [StarRocks GitHub](https://github.com/StarRocks/starrocks)

**Need help with StarRocks?** [Contact me](https://n.demir.io/contact/)

---
