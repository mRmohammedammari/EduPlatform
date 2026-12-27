#!/usr/bin/env bash
# Obtains the first TLS certificate for DOMAIN and starts the production stack.
#   scripts/deploy/init-letsencrypt.sh             # Let's Encrypt (DNS must point at the VPS)
#   scripts/deploy/init-letsencrypt.sh --staging   # test against the staging CA (no rate limits)
#   scripts/deploy/init-letsencrypt.sh --self-signed  # no domain yet: 1-year self-signed cert
#   scripts/deploy/init-letsencrypt.sh --force     # replace an existing certificate
# Renewals are then automatic (certbot service + periodic nginx reload).
source "$(dirname "${BASH_SOURCE[0]}")/../ops/common.sh"
cd "$REPO_ROOT" || exit 1

staging=false; self_signed=false; force=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --staging) staging=true; shift ;;
    --self-signed) self_signed=true; shift ;;
    --force) force=true; shift ;;
    *) die "Unknown option: $1" ;;
  esac
done

# Relative on purpose: docker.exe under Git Bash cannot read MSYS absolute paths.
env_file=".env.production"
load_env_file "$env_file"
[[ -n "${DOMAIN:-}" ]] || die "DOMAIN is missing from $env_file."
compose=(docker compose --env-file "$env_file" -f docker-compose.yml -f docker-compose.prod.yml)
live="/etc/letsencrypt/live/$DOMAIN"

if ! $force && "${compose[@]}" run --rm --no-deps --entrypoint sh certbot -c "test -f /etc/letsencrypt/renewal/$DOMAIN.conf"; then
  log "A Let's Encrypt certificate for $DOMAIN already exists (use --force to replace it)."
  compose_up "${compose[@]}"
  exit 0
fi

days=1; $self_signed && days=365
log "Creating a temporary self-signed certificate ($days day(s)) so nginx can start"
"${compose[@]}" run --rm --no-deps --entrypoint sh certbot -c \
  "rm -rf '$live' /etc/letsencrypt/archive/'$DOMAIN' /etc/letsencrypt/renewal/'$DOMAIN.conf' && mkdir -p '$live' && \
   openssl req -x509 -nodes -newkey rsa:2048 -days $days -subj '/CN=$DOMAIN' \
     -keyout '$live/privkey.pem' -out '$live/fullchain.pem'"

log "Starting the stack"
"${compose[@]}" build api web
compose_up "${compose[@]}"

if $self_signed; then
  log "Self-signed certificate installed. Browsers will warn; rerun without --self-signed once DNS points here."
  exit 0
fi

[[ -n "${LETSENCRYPT_EMAIL:-}" ]] || die "LETSENCRYPT_EMAIL is missing from $env_file."
log "Requesting a Let's Encrypt certificate for $DOMAIN"
"${compose[@]}" run --rm --no-deps --entrypoint sh certbot -c \
  "rm -rf '$live' /etc/letsencrypt/archive/'$DOMAIN' /etc/letsencrypt/renewal/'$DOMAIN.conf'"
staging_arg=(); $staging && staging_arg=(--staging)
if ! "${compose[@]}" run --rm --no-deps --entrypoint certbot certbot certonly \
  --webroot -w /var/www/certbot -d "$DOMAIN" \
  --email "$LETSENCRYPT_EMAIL" --agree-tos --no-eff-email --rsa-key-size 4096 --non-interactive \
  "${staging_arg[@]}"; then
  # Put a placeholder back so nginx can still restart while the DNS/firewall issue is fixed.
  "${compose[@]}" run --rm --no-deps --entrypoint sh certbot -c \
    "mkdir -p '$live' && openssl req -x509 -nodes -newkey rsa:2048 -days 30 -subj '/CN=$DOMAIN' \
       -keyout '$live/privkey.pem' -out '$live/fullchain.pem'"
  die "Let's Encrypt validation failed. Check that $DOMAIN resolves to this server and port 80 is open, then rerun."
fi

"${compose[@]}" exec nginx nginx -s reload
log "Certificate installed for https://$DOMAIN"
