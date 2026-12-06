const http = require('http');
const provider = process.env.NODE_PROVIDER || 'render';
const node = process.env.NODE_ID || 'n1';
const started = Date.now();
const srv = http.createServer((q, r) => {
  const body = JSON.stringify({
    ok: true, provider, node,
    path: q.url,
    uptimeSec: Math.round((Date.now() - started) / 1000),
    ts: Date.now(),
  });
  r.writeHead(200, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
  r.end(body);
});
srv.listen(process.env.PORT || 10000, () => console.log(`node-agent up provider=${provider} node=${node} port=${process.env.PORT || 10000}`));
