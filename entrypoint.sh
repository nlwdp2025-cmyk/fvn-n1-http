#!/bin/sh
# S6 proxy kernel bootstrap: render config template with env-injected secret values.
# Missing uuid = kernel disabled (identity route still serves; acceptance marker intact).
set -e
UUID="${N1_PROXY_UUID:-}"
WS_PATH="${N1_PROXY_PATH:-/ws}"
K_PORT="${PROXY_PORT:-8081}"
if [ -n "$UUID" ]; then
  sed -e "s#__PROXY_UUID__#${UUID}#g" \
      -e "s#__PROXY_PATH__#${WS_PATH}#g" \
      -e "s#__PROXY_PORT__#${K_PORT}#g" \
      /app/config.json.tmpl > /tmp/config.json
  sing-box run -c /tmp/config.json > /tmp/sb.log 2>&1 &
  echo "proxy kernel started port=${K_PORT} path=${WS_PATH}"
else
  echo "proxy kernel disabled (N1_PROXY_UUID missing)"
fi
exec node server.js