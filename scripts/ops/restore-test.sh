#!/usr/bin/env bash
# Non-destructive restore test: restores a backup into a scratch PostgreSQL database and a
# scratch Cassandra keyspace, compares row counts with the backup, checks the archives,
# then drops the scratch copies. Production data is never touched.
#
# Usage: scripts/ops/restore-test.sh BACKUP_DIR
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

backup="${1:-}"
[[ -n "$backup" && -d "$backup" ]] || die "Usage: restore-test.sh BACKUP_DIR"
backup="$(cd "$backup" && pwd)"
scratch_db=edu_restore_check
scratch_ks=edu_platform_restore_check

cleanup() {
  psql_exec -d postgres -c "DROP DATABASE IF EXISTS $scratch_db WITH (FORCE);" >/dev/null 2>&1 || true
  cqlsh_exec -e "DROP KEYSPACE IF EXISTS $scratch_ks;" >/dev/null 2>&1 || true
  docker exec "$CASSANDRA_CONTAINER" rm -rf /tmp/edu-restore-check >/dev/null 2>&1 || true
}
trap cleanup EXIT

log "Verifying checksums"
(cd "$backup" && sha256sum --quiet -c SHA256SUMS) || die "Checksum verification failed."

log "PostgreSQL: restoring into scratch database $scratch_db"
cleanup
psql_exec -d postgres -c "CREATE DATABASE $scratch_db OWNER $PG_USER;" >/dev/null
docker exec -i "$PG_CONTAINER" pg_restore -U "$PG_USER" -d "$scratch_db" --no-owner --exit-on-error < "$backup/postgres.dump"
diff <(pg_row_counts "$scratch_db") "$backup/postgres-counts.tsv" \
  || die "PostgreSQL restored row counts differ from the backup."
log "PostgreSQL OK: $(wc -l < "$backup/postgres-counts.tsv") tables, $(awk -F'\t' '{s+=$2} END {print s+0}' "$backup/postgres-counts.tsv") rows"

log "Cassandra: restoring into scratch keyspace $scratch_ks"
cassandra_schema_for "$backup/cassandra/schema.cql" "$scratch_ks" | cqlsh_stdin >/dev/null
docker exec "$CASSANDRA_CONTAINER" mkdir -p /tmp/edu-restore-check
# fd 3 keeps docker commands inside the loop from consuming the table list.
while IFS=$'\t' read -r table expected <&3; do
  docker exec -i "$CASSANDRA_CONTAINER" sh -c "cat > /tmp/edu-restore-check/$table.csv" < "$backup/cassandra/$table.csv"
  cqlsh_exec -e "COPY $scratch_ks.$table FROM '/tmp/edu-restore-check/$table.csv' WITH HEADER = TRUE;" >/dev/null
  actual="$(cassandra_count "$scratch_ks" "$table")"
  [[ "$actual" == "$expected" ]] || die "Cassandra $table: expected $expected rows, restored $actual."
  log "Cassandra $table OK: $actual rows"
done 3< "$backup/cassandra/counts.tsv"

for archive in media.tar.gz keys-api.tar.gz keys-web.tar.gz; do
  [[ -f "$backup/$archive" ]] || continue
  entries="$(tar tzf "$backup/$archive" | wc -l)" || die "$archive is not a readable archive."
  log "$archive OK: $entries entries"
done

if [[ -f "$backup/sqlserver.bak" ]]; then
  log "sqlserver.bak present ($(du -h "$backup/sqlserver.bak" | cut -f1)); verified with RESTORE VERIFYONLY at backup time"
fi

log "Restore test passed for $backup"
