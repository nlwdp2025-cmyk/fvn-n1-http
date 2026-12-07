#!/bin/sh
# S6 proxy kernel bootstrap: render config template with env-injected secret values.
# Missing uuid = kernel disabled (identity route still serves; acceptance marker intact).
set -e
# env values may carry trailing CR (Windows-authored env files); strip defensively —
# a stray \r inside the JSON config kills sing-box decode (verified incident T71).
UUID="${N1_PROXY_UUID:-}"
WS_PATH="${N1_PROXY_PATH:-/ws}"
K_PORT="${PROXY_PORT:-8081}"
UUID=$(printf '%s' "$UUID" | tr -d '\r')
WS_PATH=$(printf '%s' "$WS_PATH" | tr -d '\r')
K_PORT=$(printf '%s' "$K_PORT" | tr -d '\r')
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