#!/usr/bin/env bash
# Restores a backup produced by backup.sh into the running Docker stack and verifies
# row counts. Used for the initial VPS migration and for disaster recovery.
#
# Usage: scripts/ops/restore.sh BACKUP_DIR --yes [--skip-media] [--skip-keys]
#
# Prerequisites: postgres and cassandra running; api/web containers created
# (`docker compose ... up -d --no-start` or a previous `up`). The script stops api/web,
# replaces PostgreSQL, Cassandra, media and Data Protection keys, then restarts them.
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

backup="${1:-}"; shift || true
confirmed=false; skip_media=false; skip_keys=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --yes) confirmed=true; shift ;;
    --skip-media) skip_media=true; shift ;;
    --skip-keys) skip_keys=true; shift ;;
    *) die "Unknown option: $1" ;;
  esac
done

[[ -n "$backup" && -d "$backup" ]] || die "Usage: restore.sh BACKUP_DIR --yes"
$confirmed || die "Restoring replaces all production data. Re-run with --yes to confirm."
backup="$(cd "$backup" && pwd)"

log "Verifying checksums"
(cd "$backup" && sha256sum --quiet -c SHA256SUMS) || die "Checksum verification failed."

container_running "$PG_CONTAINER" || die "$PG_CONTAINER is not running."
container_running "$CASSANDRA_CONTAINER" || die "$CASSANDRA_CONTAINER is not running."
container_exists "$API_CONTAINER" || die "$API_CONTAINER does not exist; create it with 'docker compose up -d --no-start'."

log "Stopping api/web during the restore"
docker stop "$API_CONTAINER" >/dev/null 2>&1 || true
container_exists "$WEB_CONTAINER" && docker stop "$WEB_CONTAINER" >/dev/null 2>&1 || true

log "Restoring PostgreSQL"
psql_exec -d postgres -c "DROP DATABASE IF EXISTS \"$PG_DB\" WITH (FORCE);" >/dev/null
psql_exec -d postgres -c "CREATE DATABASE \"$PG_DB\" OWNER $PG_USER;" >/dev/null
docker exec -i "$PG_CONTAINER" pg_restore -U "$PG_USER" -d "$PG_DB" --no-owner --exit-on-error < "$backup/postgres.dump"
diff <(pg_row_counts "$PG_DB") "$backup/postgres-counts.tsv" \
  || die "PostgreSQL row counts differ from the backup."
log "PostgreSQL row counts match ($(wc -l < "$backup/postgres-counts.tsv") tables)"

log "Restoring Cassandra"
cassandra_schema_for "$backup/cassandra/schema.cql" "$CASSANDRA_KEYSPACE" | cqlsh_stdin >/dev/null
docker exec "$CASSANDRA_CONTAINER" sh -c 'rm -rf /tmp/edu-import && mkdir -p /tmp/edu-import'
# fd 3 keeps docker commands inside the loop from consuming the table list.
while IFS=$'\t' read -r table expected <&3; do
  cqlsh_exec -e "TRUNCATE $CASSANDRA_KEYSPACE.$table;" >/dev/null
  docker exec -i "$CASSANDRA_CONTAINER" sh -c "cat > /tmp/edu-import/$table.csv" < "$backup/cassandra/$table.csv"
  cqlsh_exec -e "COPY $CASSANDRA_KEYSPACE.$table FROM '/tmp/edu-import/$table.csv' WITH HEADER = TRUE;" >/dev/null
  actual="$(cassandra_count "$CASSANDRA_KEYSPACE" "$table")"
  [[ "$actual" == "$expected" ]] || die "Cassandra $table: expected $expected rows, found $actual."
  log "Cassandra $table: $actual rows"
done 3< "$backup/cassandra/counts.tsv"
docker exec "$CASSANDRA_CONTAINER" rm -rf /tmp/edu-import

if ! $skip_media; then
  log "Restoring media"
  docker run --rm -i --volumes-from "$API_CONTAINER" alpine:3.20 \
    sh -c 'rm -rf /app/wwwroot/uploads/* && tar xzf - -C /app/wwwroot' < "$backup/media.tar.gz"
fi

if ! $skip_keys; then
  log "Restoring Data Protection keys (keeps existing sessions and protected payloads valid)"
  docker run --rm -i --volumes-from "$API_CONTAINER" alpine:3.20 \
    sh -c 'rm -rf /var/aspnet-keys/* && tar xzf - -C /var/aspnet-keys' < "$backup/keys-api.tar.gz"
  if [[ -f "$backup/keys-web.tar.gz" ]] && container_exists "$WEB_CONTAINER"; then
    docker run --rm -i --volumes-from "$WEB_CONTAINER" alpine:3.20 \
      sh -c 'rm -rf /var/aspnet-keys/* && tar xzf - -C /var/aspnet-keys' < "$backup/keys-web.tar.gz"
  fi
fi

log "Starting api/web"
docker start "$API_CONTAINER" >/dev/null
container_exists "$WEB_CONTAINER" && docker start "$WEB_CONTAINER" >/dev/null
log "Restore complete from $backup"
