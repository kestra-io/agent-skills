# Docker Compose install

Four recipes in `docker-compose/`, each a Markdown file holding the compose YAML in a code block. Each runs Kestra as one `server standalone` service (server, worker, scheduler together) next to its backend containers.

## Pick a recipe

Start from the smallest one that fits. Move up only on a measured need.

| Recipe | Repository / queue | Edition | Pick when |
|---|---|---|---|
| `jdbc-postgres` | Postgres / Postgres | OSS, EE | Default. Evaluation, small to mid-size, fewest moving parts |
| `jdbc-postgres-redis` | Postgres / Redis | EE only | Lower queue latency and higher throughput without Kafka. Fails on OSS (no Redis queue) |
| `elasticsearch-redis` | Elasticsearch / Redis | EE only | Not a pairing the Kestra docs describe (they pair Elasticsearch with Kafka). Confirm with Kestra before using |
| `elasticsearch-kafka` | Elasticsearch / Kafka | EE | High throughput, distributed, your team already runs Kafka |

Ask for expected concurrency and data volume if the user did not say. No answer: `jdbc-postgres`.

Redis, Elasticsearch and Kafka backends are Enterprise only, so the three EE recipes need a license (see `ee.md`) and use the EE image (`kestra-ee`). On OSS only `jdbc-postgres` works. The EE recipes were checked for syntax only, not run against a license: check their keys against the Kestra docs for the chosen version.

Tested on Kestra 2.0.x and 1.3.x (`jdbc-postgres`). Set `KESTRA_VERSION` to the chosen major.

## Steps

0. EE recipes only: they use the `registry.kestra.io/docker/kestra-ee` image. Log in first with the license credentials from `ee.md`: the user runs `docker login registry.kestra.io` in their own terminal and types the credentials at the prompt. The agent never reads or passes them. Check the registry name and credentials against the Kestra docs for your version.
1. Copy the recipe and create the env file (`chmod 600` also fixes a `.env` left over from an earlier run):
   ```bash
   # write the YAML block of docker-compose/jdbc-postgres.md to docker-compose.yml
   (umask 077; touch .env; chmod 600 .env)
   ```
2. Fill `.env` with the variables of the recipe (table below), one `NAME=value` per line. Pin `KESTRA_VERSION` to a real tag, which has a `v` prefix on 2.0 (for example `v2.0.14`, check the registry). Generate service passwords with `openssl rand -hex 24` (URI-safe: Redis passwords go into a URI, and `/` or `+` from base64 break it). The OSS basic-auth admin password needs an uppercase letter, a lowercase letter and a digit, and hex has no uppercase: use `"$(openssl rand -hex 16)A"` for it, or the server answers 401 to the right credentials with no log line. Never paste a secret into the compose file.
3. Validate: `docker compose config -q`
4. Start: `docker compose up -d`
5. Verify with the health checks (`health.md`), then hand off to `operating-instances`.

## Env file variables

Required for every recipe: `KESTRA_VERSION`, `POSTGRES_PASSWORD`, `KESTRA_ADMIN_EMAIL`, `KESTRA_ADMIN_PASSWORD`.

| Recipe | Also required |
|---|---|
| `jdbc-postgres` | none |
| `jdbc-postgres-redis` | `REDIS_PASSWORD`, `KESTRA_EE_LICENSE_ID`, `KESTRA_EE_LICENSE_FINGERPRINT`, `KESTRA_EE_LICENSE_KEY` |
| `elasticsearch-redis` | `REDIS_PASSWORD`, the three `KESTRA_EE_LICENSE_*` |
| `elasticsearch-kafka` | the three `KESTRA_EE_LICENSE_*` |

Optional: `KESTRA_HTTP_PORT` (8080), `KESTRA_MANAGEMENT_PORT` (8081), `KESTRA_BIND` (`127.0.0.1`), `KESTRA_MANAGEMENT_BIND` (`127.0.0.1`).

## Notes

- Compose reads `.env`, but a variable already exported in your shell wins over it. If a change in `.env` (for example `KESTRA_VERSION`) seems ignored, check `env | grep KESTRA`.
- Host ports 8080 and 8081 are set with `KESTRA_HTTP_PORT` and `KESTRA_MANAGEMENT_PORT` in `.env`. Check they are free first (`ss -ltn`).
- The UI port binds to `127.0.0.1` by default. Set `KESTRA_BIND=0.0.0.0` in `.env` only when the host sits behind a firewall or reverse proxy, and never on a shared network. The management port (8081, health and metrics) has its own `KESTRA_MANAGEMENT_BIND`, also `127.0.0.1` by default. Do not expose it.
- The Docker socket mount lets Docker-based tasks run. It gives the container control of the host Docker. Drop it if no flow uses Docker tasks.
- Dedicated workers: run extra containers with `command: server worker` on the same config. Remote workers over gRPC are EE.
- Storage defaults to a local volume. For S3, GCS or Azure use the backend config generator (`backend-config.md`).
- Upstream `kestra-io/deployment-recipes` still has these recipes as stubs. These templates can be proposed back there later.
