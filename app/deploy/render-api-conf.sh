#!/bin/sh
# Writes /etc/nginx/buddy-api.conf: proxies /v1, /fed and /healthz to the
# app's Decillion node, on the app's own origin.
#
# Default: https://preview.decillionai.com, or DECILLION_API_URL.
# `./buddy.sh up --local` sets DECILLION_API_URL=http://localhost:8080 (a
# self-hosted Decillion stack on the host), which this renders as the static
# buddy-api.local.conf instead of the template below: nginx's own `resolver`
# only speaks real DNS and cannot resolve "localhost".
#
# Also writes /etc/nginx/buddy-payments.conf: with BUDDY_PAYMENTS_URL set (the
# Bale payments gateway, docs/bale-payments.md) it proxies /_buddy/ there, so a
# web build made with PAYMENTS_BASE_URL=same-origin reaches it on the page's own
# origin (the gateway sends no CORS headers). Unset: the file is empty.
# BUDDY_PAYMENTS_RESOLVER (default 1.1.1.1 8.8.8.8) is the DNS server nginx asks
# for the gateway's name; docker compose sets it to Docker's own, 127.0.0.11.
#
# Run before nginx starts: the release entrypoint
# (docker-entrypoint.d/15-buddy-web.sh) and the debug server
# (tool/debug_server.sh) both call this.
set -eu

DECILLION_API_URL="${DECILLION_API_URL:-https://preview.decillionai.com}"
DECILLION_API_URL="${DECILLION_API_URL%/}"
case "$DECILLION_API_URL" in
  http://*|https://*) ;;
  *)
    echo "DECILLION_API_URL must be an http(s) URL: $DECILLION_API_URL" >&2
    exit 1
    ;;
esac

if [ -z "${DECILLION_API_HOST:-}" ]; then
  DECILLION_API_HOST="${DECILLION_API_URL#*://}"
  DECILLION_API_HOST="${DECILLION_API_HOST%%/*}"
  DECILLION_API_HOST="${DECILLION_API_HOST%%:*}"
fi

case "$DECILLION_API_HOST" in
  localhost|127.0.0.1)
    cp /etc/nginx/buddy-api.local.conf /etc/nginx/buddy-api.conf
    ;;
  *)
    # Public resolvers: Render has no Docker DNS at 127.0.0.11. Override with
    # DECILLION_API_RESOLVER (space-separated addresses) if needed.
    DECILLION_API_RESOLVER="${DECILLION_API_RESOLVER:-1.1.1.1 8.8.8.8}"
    export DECILLION_API_URL DECILLION_API_HOST DECILLION_API_RESOLVER
    envsubst '${DECILLION_API_URL} ${DECILLION_API_HOST} ${DECILLION_API_RESOLVER}' \
      < /etc/nginx/buddy-api.decillion.template \
      > /etc/nginx/buddy-api.conf
    ;;
esac

# The optional payments gateway, on the same origin under /_buddy/.
payments="${BUDDY_PAYMENTS_URL:-}"
payments="${payments%/}"
if [ -z "$payments" ]; then
  : > /etc/nginx/buddy-payments.conf
else
  case "$payments" in
    http://*|https://*) ;;
    *)
      echo "BUDDY_PAYMENTS_URL must be an http(s) URL: $payments" >&2
      exit 1
      ;;
  esac
  cat > /etc/nginx/buddy-payments.conf <<CONF
location ^~ /_buddy/ {
    # Resolved per request so nginx starts before the gateway does.
    resolver ${BUDDY_PAYMENTS_RESOLVER:-1.1.1.1 8.8.8.8} ipv6=off valid=30s;
    set \$buddy_payments ${payments};
    proxy_pass \$buddy_payments;
    proxy_http_version 1.1;
    proxy_ssl_server_name on;
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_read_timeout 60s;
}
CONF
fi
