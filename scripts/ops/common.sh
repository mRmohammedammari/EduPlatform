#!/usr/bin/env bash
# Shared helpers for scripts/ops/*.sh. Works on Linux (VPS) and Git Bash on Windows.
set -euo pipefail

# Git Bash would otherwise rewrite container paths such as /tmp into Windows paths.
export MSYS_NO_PATHCONV=1

PG_CONTAINER=eduplatform_postgres
CASSANDRA_CONTAINER=cassandra_edu
API_CONTAINER=eduplatform_api
WEB_CONTAINER=eduplatform_web
SQLSERVER_CONTAINER=sqlserver_edu
PG_USER=eduplatform
PG_DB=EduPlatformDB
CASSANDRA_KEYSPACE=edu_platform

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

log() { printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*" >&2; }
die() { log "ERROR: $*"; exit 1; }

# Loads KEY=VALUE pairs without executing the file (values may contain shell characters).
load_env_file() {
  local file="$1" line key value
  [[ -f "$file" ]] || die "Environment file not found: $file"
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%$'\r'}"
    [[ -z "$line" || "$line" == \#* || "$line" != *=* ]] && continue
    key="${line%%=*}"; value="${line#*=}"
    key="$(echo "$key" | tr -d '[:space:]')"
    if [[ "$value" == \"*\" || "$value" == \'*\' ]]; then value="${value:1:${#value}-2}"; fi
    [[ -z "${!key:-}" ]] && export "$key=$value"
  done < "$file"
}

container_running() {
  [[ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null || true)" == "true" ]]
}

container_exists() {
  docker inspect "$1" >/dev/null 2>&1
}

psql_exec() {
  docker exec -i "$PG_CONTAINER" psql -v ON_ERROR_STOP=1 -U "$PG_USER" "$@"
}

# Prints "table<TAB>rows" for every table of the public schema, sorted by name.
pg_row_counts() {
  local database="$1"
  psql_exec -d "$database" -At -F $'\t' <<'SQL' | tr -d '\r' | sort
SELECT format('SELECT %L, count(*) FROM %I.%I', table_name, table_schema, table_name)
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
ORDER BY table_name \gexec
SQL
}

cqlsh_exec() {
  docker exec "$CASSANDRA_CONTAINER" cqlsh "$@"
}

# Same as cqlsh_exec but feeds a CQL script from stdin.
cqlsh_stdin() {
  docker exec -i "$CASSANDRA_CONTAINER" cqlsh "$@"
}

cassandra_tables() {
  local keyspace="$1"
  cqlsh_exec -e "SELECT table_name FROM system_schema.tables WHERE keyspace_name = '$keyspace';" \
    | tr -d '\r' | grep -vE 'table_name|^-+|^\(|^[[:space:]]*$' | tr -d ' ' | sort
}

cassandra_count() {
  cqlsh_exec -e "SELECT COUNT(*) FROM $1.$2;" | tr -d '\r ' | grep -E '^[0-9]+$' | head -n1
}

# `docker compose up -d` with retries: a recreated Kafka broker can exit once while
# ZooKeeper still holds its previous session (~20 s); the restart policy then recovers it.
compose_up() {
  local attempt
  for attempt in 1 2 3; do
    if "$@" up -d --remove-orphans; then return 0; fi
    log "Stack not ready yet (attempt $attempt/3); retrying in 30 s"
    sleep 30
  done
  die "docker compose up failed after 3 attempts."
}

# Makes a DESCRIBE KEYSPACE dump idempotent and optionally renames the keyspace.
cassandra_schema_for() {
  local schema_file="$1" target_keyspace="$2"
  sed -E \
    -e "s/\b${CASSANDRA_KEYSPACE}\./${target_keyspace}./g" \
    -e "s/KEYSPACE ${CASSANDRA_KEYSPACE} /KEYSPACE ${target_keyspace} /" \
    -e 's/CREATE (KEYSPACE|TABLE|INDEX|CUSTOM INDEX|TYPE|MATERIALIZED VIEW|FUNCTION|AGGREGATE) (IF NOT EXISTS )?/CREATE \1 IF NOT EXISTS /' \
    "$schema_file"
}
