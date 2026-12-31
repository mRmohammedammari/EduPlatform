#!/usr/bin/env bash
# Deploys (or updates) EduPlatform on the VPS.
#   scripts/deploy/deploy.sh                 # pull, back up, rebuild, restart, health check
#   scripts/deploy/deploy.sh --no-pull       # deploy the current checkout
#   scripts/deploy/deploy.sh --skip-backup   # skip the pre-deployment backup
source "$(dirname "${BASH_SOURCE[0]}")/../ops/common.sh"
cd "$REPO_ROOT" || exit 1

pull=true; backup=true
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-pull) pull=false; shift ;;
    --skip-backup) backup=false; shift ;;
    *) die "Unknown option: $1" ;;
  esac
done

# Relative on purpose: docker.exe under Git Bash cannot read MSYS absolute paths.
env_file=".env.production"
load_env_file "$env_file"
for name in DOMAIN POSTGRES_PASSWORD JWT_SECRET_KEY CORS_ALLOWED_ORIGIN PUBLIC_BASE_URL; do
  [[ -n "${!name:-}" ]] || die "$name is missing from $env_file."
done
[[ "$(stat -c '%a' "$env_file" 2>/dev/null || echo 600)" == "600" ]] \
  || log "WARNING: $env_file should be chmod 600."
compose=(docker compose --env-file "$env_file" -f docker-compose.yml -f docker-compose.prod.yml)

if $pull; then
  log "Updating the checkout"
  git pull --ff-only
fi

# A first deployment on a fresh server has containers but no Cassandra keyspace yet, so the
# Cassandra export would fail and abort the script before init.cql runs. Skip the backup then.
if $backup && container_running "$PG_CONTAINER" && container_running "$CASSANDRA_CONTAINER" \
   && cqlsh_exec -e "DESCRIBE KEYSPACE $CASSANDRA_KEYSPACE;" >/dev/null 2>&1; then
  log "Pre-deployment backup"
  bash scripts/ops/backup.sh --env-file "$env_file" >/dev/null
fi

log "Building images"
"${compose[@]}" build api web

log "Starting services"
compose_up "${compose[@]}"

# Fresh servers have no Cassandra keyspace until a backup is restored or init.cql runs.
if ! cqlsh_exec -e "DESCRIBE KEYSPACE $CASSANDRA_KEYSPACE;" >/dev/null 2>&1; then
  log "Cassandra keyspace missing: applying scripts/cassandra/init.cql"
  cqlsh_stdin < scripts/cassandra/init.cql >/dev/null
  cqlsh_stdin < scripts/cassandra/002_add_activity_session_id.cql >/dev/null || true
fi

log "Waiting for api and web to become healthy"
for _ in $(seq 1 60); do
  api="$(docker inspect -f '{{.State.Health.Status}}' "$API_CONTAINER" 2>/dev/null || echo missing)"
  web="$(docker inspect -f '{{.State.Health.Status}}' "$WEB_CONTAINER" 2>/dev/null || echo missing)"
  [[ "$api" == healthy && "$web" == healthy ]] && break
  sleep 5
done
[[ "$api" == healthy && "$web" == healthy ]] || die "Services not healthy (api=$api, web=$web). See: docker compose logs api web"

log "Smoke test through nginx"
https_port="${NGINX_HTTPS_PORT:-443}"
curl_args=(-fsS --max-time 15 --resolve "$DOMAIN:$https_port:127.0.0.1")
"${compose[@]}" run --rm --no-deps --entrypoint sh certbot -c "test -f /etc/letsencrypt/renewal/$DOMAIN.conf" \
  || curl_args+=(-k)
curl "${curl_args[@]}" "https://$DOMAIN:$https_port/health" >/dev/null || die "Health check through nginx failed."
curl "${curl_args[@]}" "https://$DOMAIN:$https_port/api/courses/categories" >/dev/null || die "Catalogue API failed."
curl "${curl_args[@]}" "https://$DOMAIN:$https_port/" >/dev/null || die "Web frontend failed."

docker image prune -f >/dev/null
log "Deployment OK: https://$DOMAIN"
