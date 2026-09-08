# StarRocks Docker cluster

Run **3 frontend + 3 backend nodes** from one checkout of `main`. Select the
StarRocks release with **`STARROCKS_VERSION`**; no version branches, copied
folders, or local image builds are needed.

The Compose file uses the official `starrocks/fe-ubuntu` and
`starrocks/be-ubuntu` images. Each image supplies its matching Java runtime,
native libraries, JVM options, and cache defaults. Shared settings in `config/`
are applied over those defaults when a node starts.

## Quick start

Docker Engine and Docker Compose v2 are required. The official images provide
AMD64 and ARM64 variants; runtime validation in this repository uses AMD64.
Allow memory for three FE heaps (4 GiB each by default), three backends, and the
operating system. Adjust `FE_HEAP_SIZE` and `BE_MEM_LIMIT` for your host.
Keep at least 5 GiB free on the metadata filesystem after pulling the images;
StarRocks checks this during frontend startup. Allow additional space for data.

```bash
git clone https://github.com/ndemir/docker-starrocks.git
cd docker-starrocks
cp .env.example .env

# Edit STARROCKS_VERSION in .env to select the release.
docker compose up -d
./init-cluster.sh

# Connect through the MySQL protocol.
docker compose exec fe1 mysql -h 127.0.0.1 -P 9030 -u root
```

**Web UI:** http://localhost:8030. An installed host MySQL client can connect
with `mysql -h 127.0.0.1 -P 9030 -u root`.

Initialization waits for SQL readiness, registers missing nodes, and reports
success only when all six nodes are alive. It can be run again after restarting
or switching back to an existing version. Set `INIT_TIMEOUT_SECONDS` to change
the default 180-second wait for each readiness stage.

## Choose a version

Change just `STARROCKS_VERSION` in `.env`, or export it in your shell:

```bash
# Stop the current cluster while preserving its data.
docker compose down

export STARROCKS_VERSION=3.5.5
# Other regression targets: 3.4.5 and 4.1.0.
docker compose up -d
./init-cluster.sh
```

Exported variables override `.env`. Keep the same environment for `up`, `down`,
initialization, and other management commands. Edit `.env` to persist a choice
between shell sessions. `.env` is ignored by Git; `.env.example` is the template.

Both FE and BE use the same image tag. Additional published tags can use this
mechanism, but should be validated with `tests/smoke-test.sh` before adoption.

**4.1.0 limitation:** upstream reports intermittent backend startup failures in
4.1.0 containers and recommends 4.1.1 or later. Selecting 4.1.0 does not fix this
binary defect. See the [4.1 release notes](https://docs.starrocks.io/releasenotes/release-4.1/).

## Data and version switching

Data and log volume names include the Compose project and selected version,
for example `starrocks-3.5.5-fe1-meta` and `starrocks-4.1.0-be1-storage`.
Changing versions starts a separate cluster; switching back reuses that
version's saved data. A custom Compose project name also gets its own volumes.
Set `COMPOSE_PROJECT_NAME` in `.env` or export it when using a custom project,
so initialization and management commands address the same cluster.

Run one cluster at a time on a host: the host ports and `172.30.0.0/16` subnet
are shared. These six containers provide node redundancy on one host, not
protection against failure of that host.

Version selection is not a data migration. For an existing cluster, follow the
[official upgrade procedure](https://docs.starrocks.io/docs/deployment/manage_deployment/upgrade/)
and the release notes for the upgrade path. Do not attach newer-version data to
older images. In particular, 4.1 data cannot be downgraded directly to 3.x.

If moving from the former version branches, stop their containers before
starting this setup. Their old volume names are preserved, but are not
attached automatically to the new version-specific volumes.

## Configuration

| Setting | Default | Purpose |
| --- | --- | --- |
| `STARROCKS_VERSION` | Required; template selects `4.1.0` | Matching FE and BE image tag |
| `FE_HEAP_SIZE` | `4g` | Maximum heap per FE; other JVM options stay release-specific |
| `BE_MEM_LIMIT` | `80%` | Memory limit per BE; an absolute value such as `4G` is also accepted |

Edit `config/fe.conf` or `config/be.conf` for shared overrides, then restart the
nodes. Configuration is rendered inside each container; the repository files
are mounted read-only. Overrides removed from these files revert to the image's
defaults on the next restart. Cache settings are intentionally left to the
selected release because their names and behavior differ between 3.x and 4.x.
After changing memory settings in `.env`, run `docker compose up -d` to recreate
the containers with the new environment values.

## Management

```bash
docker compose ps
docker compose logs -f

# StarRocks also writes logs to persistent volumes.
docker compose exec fe1 tail -n 100 /opt/starrocks/fe/log/fe.out
docker compose exec be1 tail -n 100 /opt/starrocks/be/log/be.out

# Restart without changing the selected version or its data.
docker compose restart
./init-cluster.sh

# Stop while preserving data.
docker compose down

# Reset ONLY the currently selected project/version (deletes its data).
docker compose down -v
```

## Basic usage

```sql
CREATE DATABASE demo;
USE demo;
CREATE TABLE events (
    event_time DATETIME,
    user_id BIGINT,
    event_type VARCHAR(50)
) DISTRIBUTED BY HASH(user_id) BUCKETS 8;

SHOW FRONTENDS;
SHOW BACKENDS;
```

## Validation

Validated on 2026-09-08 using Compose v2 with Podman on Linux AMD64:

| Version | Six live nodes, repeat initialization, replicated write/read |
| --- | --- |
| `3.4.5` | Passed |
| `3.5.5` | Passed |
| `4.1.0` | Passed; container recreation also preserved stored rows |

The constrained test host used 512 MiB FE heaps, 768 MiB BE limits, and a
temporary metadata filesystem to satisfy the 5 GiB free-space check. Backend
data used named volumes. These are smoke tests, not performance benchmarks or
in-place upgrade tests.

Local regression checks on Linux (Python 3, Docker Compose v2, and ShellCheck):

```bash
python3 -m unittest discover -s tests -v
shellcheck init-cluster.sh fe/start-fe.sh be/start-be.sh scripts/configure-node.sh tests/smoke-test.sh
```

To use a standalone Compose executable in the regression checks, set
`COMPOSE_COMMAND` to its path. Runtime smoke testing requires a running cluster:

```bash
tests/smoke-test.sh

# Also recreate the running cluster and verify the rows survive.
tests/smoke-test.sh --restart
```

The smoke test initializes twice to check repeatability, checks the selected
release, and creates, writes, and reads a table with three replicas. It removes
its temporary database afterwards.
The optional `--restart` check stops and recreates all six containers while
preserving their volumes.

## Learn more

- [Complete setup guide and performance analysis](https://n.demir.io/articles/introduction-to-starrocks-database-experience-and-docker-setup/)
- [StarRocks documentation](https://docs.starrocks.io/)
- [StarRocks GitHub](https://github.com/StarRocks/starrocks)
- [Contact](https://n.demir.io/contact/)
