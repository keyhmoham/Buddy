#!/bin/sh
# Runs before nginx starts (official image: /docker-entrypoint.d).
# Listen on $PORT so Render (which injects PORT) and local compose (port 80)
# share this image. The API proxy itself is rendered by render-api-conf.sh.
set -eu

port="${PORT:-80}"
case "$port" in
  ''|*[!0-9]*)
    echo "PORT must be a number: $port" >&2
    exit 1
    ;;
esac
sed -i "s/listen 80;/listen ${port};/" /etc/nginx/conf.d/default.conf

/usr/local/bin/tooti-render-api-conf

# The landing page (app/landing, in /usr/share/nginx/html/welcome). TOOTI_APP_URL is where its "Open Tooti" buttons go
# (default "/": the app on this same address). With TOOTI_LANDING_HOSTS too (space separated host names, e.g.
# "tooti.site www.tooti.site"), those hosts serve the landing page at / and send every other address to TOOTI_APP_URL;
# all other hosts keep serving the app exactly as before. See docs/landing-and-app-domains.md.
app_url="${TOOTI_APP_URL:-/}"
app_url="${app_url%/}"
[ -n "$app_url" ] || app_url="/"
case "$app_url" in
  /|http://*|https://*) ;;
  *)
    echo "TOOTI_APP_URL must be / or an http(s) URL: $app_url" >&2
    exit 1
    ;;
esac
case "$app_url" in *[\|\&\;\{\}\ ]*) echo "TOOTI_APP_URL has a character that is not allowed" >&2; exit 1 ;; esac
sed -i "s|__APP_URL__|${app_url}|g" /usr/share/nginx/html/welcome/index.html
if [ -n "${TOOTI_LANDING_HOSTS:-}" ] && [ "$app_url" != "/" ]; then
  case "$TOOTI_LANDING_HOSTS" in
    *[!A-Za-z0-9.\ -]*) echo "TOOTI_LANDING_HOSTS is a space separated list of host names: $TOOTI_LANDING_HOSTS" >&2; exit 1 ;;
  esac
  export PORT="$port" TOOTI_LANDING_HOSTS TOOTI_APP_URL="$app_url"
  envsubst '${PORT} ${TOOTI_LANDING_HOSTS} ${TOOTI_APP_URL}' < /etc/nginx/tooti-landing.template > /etc/nginx/conf.d/zz-landing.conf
fi
