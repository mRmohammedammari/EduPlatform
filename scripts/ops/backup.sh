#!/usr/bin/env bash
# Consistent backup of EduPlatform data from the running Docker stack.
#
# Usage: scripts/ops/backup.sh [--env-file FILE] [--output DIR] [--include-sqlserver] [--no-prune]
#
# Produces DIR/eduplatform-<timestamp>/ containing:
#   postgres.dump        pg_dump custom format       postgres-counts.tsv  rows per table
#   cassandra/           schema.cql, <table>.csv      cassandra/counts.tsv
#   media.tar.gz         API uploads volume            keys-api.tar.gz / keys-web.tar.gz (Data Protection)
#   sqlserver.bak        only with --include-sqlserver (rollback archive)
#   SHA256SUMS
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

env_file="$REPO_ROOT/.env.production"
[[ -f "$env_file" ]] || env_file="$REPO_ROOT/.env"
output=""
include_sqlserver=false
prune=true

while [[ $# -gt 0 ]]; do
  case "$1" in
    --env-file) env_file="$2"; shift 2 ;;
    --output) output="$2"; shift 2 ;;
    --include-sqlserver) include_sqlserver=true; shift ;;
    --no-prune) prune=false; shift ;;
    *) die "Unknown option: $1" ;;
  esac
done

load_env_file "$env_file"
output="${output:-${BACKUP_DIR:-$REPO_ROOT/backups}}"
retention_days="${BACKUP_RETENTION_DAYS:-14}"

container_running "$PG_CONTAINER" || die "$PG_CONTAINER is not running."
container_running "$CASSANDRA_CONTAINER" || die "$CASSANDRA_CONTAINER is not running."
container_exists "$API_CONTAINER" || die "$API_CONTAINER does not exist (needed for media and keys)."

target="$output/eduplatform-$(date -u '+%Y%m%dT%H%M%SZ')"
mkdir -p "$target/cassandra"
log "Backing up into $target"

log "PostgreSQL dump"
docker exec "$PG_CONTAINER" pg_dump -U "$PG_USER" -d "$PG_DB" -Fc > "$target/postgres.dump"
pg_row_counts "$PG_DB" > "$target/postgres-counts.tsv"
[[ -s "$target/postgres.dump" ]] || die "PostgreSQL dump is empty."

log "Cassandra export ($CASSANDRA_KEYSPACE)"
cqlsh_exec -e "DESCRIBE KEYSPACE $CASSANDRA_KEYSPACE;" | tr -d '\r' > "$target/cassandra/schema.cql"
: > "$target/cassandra/counts.tsv"
docker exec "$CASSANDRA_CONTAINER" sh -c 'rm -rf /tmp/edu-export && mkdir -p /tmp/edu-export'
for table in $(cassandra_tables "$CASSANDRA_KEYSPACE"); do
  cqlsh_exec -e "COPY $CASSANDRA_KEYSPACE.$table TO '/tmp/edu-export/$table.csv' WITH HEADER = TRUE;" >/dev/null
  docker exec "$CASSANDRA_CONTAINER" cat "/tmp/edu-export/$table.csv" > "$target/cassandra/$table.csv"
  printf '%s\t%s\n' "$table" "$(cassandra_count "$CASSANDRA_KEYSPACE" "$table")" >> "$target/cassandra/counts.tsv"
done
docker exec "$CASSANDRA_CONTAINER" rm -rf /tmp/edu-export

log "Media and Data Protection keys"
docker run --rm --volumes-from "$API_CONTAINER" alpine:3.20 \
  sh -c 'mkdir -p /app/wwwroot/uploads && tar czf - -C /app/wwwroot uploads' > "$target/media.tar.gz"
docker run --rm --volumes-from "$API_CONTAINER" alpine:3.20 \
  tar czf - -C /var/aspnet-keys . > "$target/keys-api.tar.gz"
if container_exists "$WEB_CONTAINER"; then
  docker run --rm --volumes-from "$WEB_CONTAINER" alpine:3.20 \
    tar czf - -C /var/aspnet-keys . > "$target/keys-web.tar.gz"
fi

if $include_sqlserver; then
  container_running "$SQLSERVER_CONTAINER" \
    || die "$SQLSERVER_CONTAINER is not running; start it with: docker compose --profile sqlserver up -d sqlserver"
  [[ -n "${SQLSERVER_SA_PASSWORD:-}" ]] || die "SQLSERVER_SA_PASSWORD is required for --include-sqlserver."
  log "SQL Server rollback backup"
  docker exec "$SQLSERVER_CONTAINER" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "$SQLSERVER_SA_PASSWORD" -C -b -Q \
    "BACKUP DATABASE [EduPlatformDB] TO DISK = N'/var/opt/mssql/data/edu-rollback.bak' WITH INIT, CHECKSUM; RESTORE VERIFYONLY FROM DISK = N'/var/opt/mssql/data/edu-rollback.bak' WITH CHECKSUM;" >/dev/null
  docker exec "$SQLSERVER_CONTAINER" cat /var/opt/mssql/data/edu-rollback.bak > "$target/sqlserver.bak"
  docker exec "$SQLSERVER_CONTAINER" rm -f /var/opt/mssql/data/edu-rollback.bak
fi

(cd "$target" && find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS)
log "PostgreSQL rows: $(awk -F'\t' '{s+=$2} END {print s+0}' "$target/postgres-counts.tsv"), Cassandra rows: $(awk -F'\t' '{s+=$2} END {print s+0}' "$target/cassandra/counts.tsv")"

if [[ -n "${BACKUP_RCLONE_REMOTE:-}" ]]; then
  command -v rclone >/dev/null || die "BACKUP_RCLONE_REMOTE is set but rclone is not installed."
  log "Off-site copy to $BACKUP_RCLONE_REMOTE"
  rclone copy "$target" "$BACKUP_RCLONE_REMOTE/$(basename "$target")"
fi

if $prune; then
  find "$output" -maxdepth 1 -type d -name 'eduplatform-*' -mtime "+$retention_days" -exec rm -rf {} +
fi

log "Backup complete: $target"
echo "$target"
