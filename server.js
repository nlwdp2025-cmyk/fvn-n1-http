const http = require('http');
const net = require('net');
const provider = process.env.NODE_PROVIDER || 'render';
const node = process.env.NODE_ID || 'n1';
const proxyPath = process.env.N1_PROXY_PATH || '/ws';
const proxyPort = Number(process.env.PROXY_PORT || 8081);
const started = Date.now();

const identity = (extra) => JSON.stringify({
  ok: true, provider, node,
  path: undefined,
  uptimeSec: Math.round((Date.now() - started) / 1000),
  ts: Date.now(),
  ...extra,
});

const srv = http.createServer((q, r) => {
  const url = (q.url || '/').split('?')[0];
  if (url === '/proxy-status') {
    // kernel liveness = TCP connect to local sing-box inbound (deterministic, no secrets)
    let kernelLog = '';
    try { kernelLog = require('fs').readFileSync('/tmp/sb.log', 'utf8').slice(-300); } catch { /* no log yet */ }
    let relayLog = '';
    try { relayLog = require('fs').readFileSync('/tmp/relay.log', 'utf8').slice(-1500); } catch { /* no log yet */ }
    const s = net.connect(proxyPort, '127.0.0.1');
    const done = up => {
      try { s.destroy(); } catch { /* already closed */ }
      r.writeHead(200, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
      r.end(identity({ proxyUp: up, proxyPort, proxyEnv: Boolean(process.env.N1_PROXY_UUID), kernelLog, relayLog }));
    };
    s.setTimeout(1500, () => done(false));
    s.on('connect', () => done(true));
    s.on('error', () => done(false));
    return;
  }
  r.writeHead(200, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
  r.end(identity({ path: q.url }));
});

// S6 ws relay: upgraded client on proxyPath → local sing-box vless+ws inbound (raw pipe both ways).
// The http parser already consumed the upgrade request, so rebuild request line+headers for the kernel.
srv.on('upgrade', (req, socket, head) => {
  const url = (req.url || '/').split('?')[0];
  if (url !== proxyPath) { socket.destroy(); return; }
  // diag: record the exact upgrade request bytes the kernel will see (headers only, no payload)
  try {
    require('fs').appendFileSync('/tmp/relay.log',
      JSON.stringify({ url: req.url, headers: req.headers }) + '\n');
  } catch { /* diag best-effort */ }
  const up = net.connect(proxyPort, '127.0.0.1');
  const kill = () => { try { socket.destroy(); } catch { /* closed */ } try { up.destroy(); } catch { /* closed */ } };
  up.on('connect', () => {
    // capture first response line from kernel (diag: what does the ws server answer?)
    let captured = false;
    up.once('data', chunk => {
      if (captured) return;
      captured = true;
      try {
        require('fs').appendFileSync('/tmp/relay.log', 'resp: ' + String(chunk).split('\r\n')[0] + '\n');
      } catch { /* diag best-effort */ }
    });
    const skip = new Set(['connection', 'upgrade', 'transfer-encoding']);
    const lines = [`${req.method} ${req.url} HTTP/1.1`];
    for (const k of Object.keys(req.headers)) {
      if (skip.has(k.toLowerCase())) continue;
      lines.push(`${k}: ${req.headers[k]}`);
    }
    lines.push('Connection: Upgrade', 'Upgrade: websocket');
    up.write(lines.join('\r\n') + '\r\n\r\n');
    if (head && head.length) up.write(head);
    socket.pipe(up);
    up.pipe(socket);
  });
  up.on('error', kill);
  socket.on('error', kill);
  socket.on('close', () => kill());
  up.on('close', () => kill());
});

srv.listen(process.env.PORT || 10000, () => console.log(`node-agent up provider=${provider} node=${node} port=${process.env.PORT || 10000} proxyPath=${proxyPath} proxyPort=${proxyPort}`));