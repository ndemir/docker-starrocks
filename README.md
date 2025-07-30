# StarRocks Docker Setup - 6-Node Cluster

Docker-based StarRocks cluster with **3 Frontend + 3 Backend nodes** for high-availability analytics.

📖 **[Complete Setup Guide & Performance Analysis](https://n.demir.io/articles/introduction-to-starrocks-database-experience-and-docker-setup/)**

*Real-world case study: 10+ minute Athena queries → 18-25 seconds • Performance vs ClickHouse, Trino, Druid • Production deployment insights from multiple consulting engagements*

## Quick Start

```bash
git clone https://github.com/ndemir/docker-starrocks.git
cd docker-starrocks

# Start cluster
docker compose up -d
./init-cluster.sh

# Connect
mysql -h 127.0.0.1 -P 9030 -u root
```

**Web UI:** http://localhost:8030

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

## Learn More

- [StarRocks Documentation](https://docs.starrocks.io/)
- [StarRocks GitHub](https://github.com/StarRocks/starrocks)

**Need help with StarRocks?** [Contact me](https://n.demir.io/contact/)

---

