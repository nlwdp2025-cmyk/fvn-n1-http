FROM node:20-alpine

# Hardening: this agent has zero runtime deps. node:20-alpine ships npm's bundled
# tree containing CRITICAL CVEs (CVE-2026-137199 cross-spawn 7.0.3 / CVE-2026-59873 tar 6.2.1)
# which trip container scanners. Drop npm/npx/corepack entirely.
RUN rm -rf /usr/local/lib/node_modules/npm \
           /usr/local/lib/node_modules/corepack \
           /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack \
    && mkdir -p /app

# S6 proxy layer: sing-box kernel baked into image (AUP T56: render 🟡 personal use OK).
# Config is code-as-template; secret values (uuid) injected from env at runtime, never in repo.
ARG SINGBOX_VERSION=1.14.8
# musl build: alpine base is musl; the default linux-amd64 asset is glibc-linked
# (missing glibc loader on musl → exec "not found" exit 127, verified locally).
RUN wget -qO- "https://github.com/SagerNet/sing-box/releases/download/v${SINGBOX_VERSION}/sing-box-${SINGBOX_VERSION}-linux-amd64-musl.tar.gz" \
    | tar -xz -C /tmp \
    && mv "/tmp/sing-box-${SINGBOX_VERSION}-linux-amd64-musl/sing-box" /usr/local/bin/sing-box \
    && chmod +x /usr/local/bin/sing-box \
    && rm -rf "/tmp/sing-box-${SINGBOX_VERSION}-linux-amd64-musl" \
    && sing-box version

WORKDIR /app
COPY server.js package.json entrypoint.sh config.json.tmpl ./

ENV NODE_ENV=production \
    NODE_PROVIDER=render \
    NODE_ID=n1 \
    PORT=10000 \
    PROXY_PORT=8081

EXPOSE 10000

HEALTHCHECK --interval=30s --timeout=4s --start-period=5s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+(process.env.PORT||10000)+'/').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

CMD ["/bin/sh", "entrypoint.sh"]