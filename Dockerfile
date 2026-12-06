FROM node:20-alpine

# Hardening: this agent has zero runtime deps. node:20-alpine ships npm's bundled
# tree containing CRITICAL CVEs (CVE-2026-137199 cross-spawn 7.0.3 / CVE-2026-59873 tar 6.2.1)
# which trip container scanners. Drop npm/npx/corepack entirely.
RUN rm -rf /usr/local/lib/node_modules/npm \
           /usr/local/lib/node_modules/corepack \
           /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack \
    && mkdir -p /app

WORKDIR /app
COPY server.js package.json ./

ENV NODE_ENV=production \
    NODE_PROVIDER=render \
    NODE_ID=n1 \
    PORT=10000
EXPOSE 10000

HEALTHCHECK --interval=30s --timeout=4s --start-period=5s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+(process.env.PORT||10000)+'/').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

CMD ["node", "server.js"]
