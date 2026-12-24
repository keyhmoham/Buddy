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
# Also writes /etc/nginx/buddy-ws.conf (see DECILLION_WS_URL below) and /etc/nginx/buddy-payments.conf: /_buddy/ proxied to the Bale payments
# gateway (docs/bale-payments.md), on the page's own origin (the gateway sends no
# CORS headers). BUDDY_PAYMENTS_URL says where it is (docker compose and the
# Render blueprint set it); unset, /_buddy/ answers 404 so the app knows at once
# that this deployment has no payments. A bare host:port gets http://.
# BUDDY_PAYMENTS_RESOLVER is the DNS server nginx asks for the gateway's name;
# default: the container's own (Docker's 127.0.0.11, Render's private network).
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

# What the node sees as its own Host: the name AND the port the node is reached at. The node lets a window's WebSocket
# (the sign-in browser, a desktop) open only when the page's Origin (set below to DECILLION_API_URL) names the same host as
# the request's Host, port included; with the port dropped here, a node at https://x:8443 refused every window.
DECILLION_API_AUTHORITY="${DECILLION_API_URL#*://}"
DECILLION_API_AUTHORITY="${DECILLION_API_AUTHORITY%%/*}"
case "$DECILLION_API_AUTHORITY" in
  *:[0-9]*) DECILLION_API_HOST_HEADER="$DECILLION_API_HOST:${DECILLION_API_AUTHORITY##*:}" ;;
  *) DECILLION_API_HOST_HEADER="$DECILLION_API_HOST" ;;
esac

case "$DECILLION_API_HOST" in
  localhost|127.0.0.1)
    cp /etc/nginx/buddy-api.local.conf /etc/nginx/buddy-api.conf
    ;;
  *)
    # Public resolvers: Render has no Docker DNS at 127.0.0.11. Override with
    # DECILLION_API_RESOLVER (space-separated addresses) if needed.
    DECILLION_API_RESOLVER="${DECILLION_API_RESOLVER:-1.1.1.1 8.8.8.8}"
    export DECILLION_API_URL DECILLION_API_HOST DECILLION_API_HOST_HEADER DECILLION_API_RESOLVER
    envsubst '${DECILLION_API_URL} ${DECILLION_API_HOST} ${DECILLION_API_HOST_HEADER} ${DECILLION_API_RESOLVER}' \
      < /etc/nginx/buddy-api.decillion.template \
      > /etc/nginx/buddy-api.conf
    ;;
esac

# The sign-in browser's window is a WebSocket, and a CDN or firewall in front of the node's public address often drops
# those while ordinary calls still work. DECILLION_WS_URL (e.g. http://host.docker.internal:8080, the node's own published
# port on this server) sends just that one path straight to the node, past the CDN. Host and Origin name that same
# address, which is what the node's origin check wants. Unset: the path goes the usual way with the rest of /v1.
ws="${DECILLION_WS_URL:-}"
ws="${ws%/}"
if [ -z "$ws" ]; then
  echo '# DECILLION_WS_URL is not set: the sign-in window goes through DECILLION_API_URL.' > /etc/nginx/buddy-ws.conf
else
  case "$ws" in
    http://*|https://*) ;;
    *)
      echo "DECILLION_WS_URL must be an http(s) URL: $ws" >&2
      exit 1
      ;;
  esac
  ws_authority="${ws#*://}"
  ws_authority="${ws_authority%%/*}"
  cat > /etc/nginx/buddy-ws.conf <<CONF
# A prefix match with ^~ wins over the regex location that proxies the rest of /v1.
location ^~ /v1/messenger/browser/ {
    proxy_pass ${ws};
    proxy_http_version 1.1;
    proxy_ssl_server_name on;
    proxy_set_header Host ${ws_authority};
    proxy_set_header Origin ${ws};
    proxy_set_header X-Forwarded-Host "";
    proxy_set_header X-Forwarded-Proto "";
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection \$connection_upgrade;
    proxy_read_timeout 3600s;
    proxy_send_timeout 3600s;
    proxy_buffering off;
}
CONF
fi

# The payments gateway, on the same origin under /_buddy/.
payments="${BUDDY_PAYMENTS_URL:-}"
payments="${payments%/}"
if [ -z "$payments" ]; then
  cat > /etc/nginx/buddy-payments.conf <<'CONF'
location ^~ /_buddy/ {
    default_type application/json;
    return 404 '{"error":"payments are not set up on this server"}';
}
CONF
else
  case "$payments" in
    http://*|https://*) ;;
    *://*)
      echo "BUDDY_PAYMENTS_URL must be an http(s) URL: $payments" >&2
      exit 1
      ;;
    *) payments="http://$payments" ;;
  esac
  resolver="${BUDDY_PAYMENTS_RESOLVER:-}"
  if [ -z "$resolver" ]; then
    resolver=$(awk '/^nameserver/ && $2 !~ /:/ {print $2; exit}' /etc/resolv.conf 2>/dev/null || true)
    resolver="${resolver:-1.1.1.1 8.8.8.8}"
  fi
  cat > /etc/nginx/buddy-payments.conf <<CONF
location ^~ /_buddy/ {
    # Resolved per request so nginx starts before the gateway does.
    resolver ${resolver} ipv6=off valid=30s;
    set \$buddy_payments ${payments};
    proxy_pass \$buddy_payments;
    proxy_http_version 1.1;
    proxy_ssl_server_name on;
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_read_timeout 60s;
}
CONF
fi
