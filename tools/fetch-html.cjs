// Fetches a Stitch screen's HTML through the download_file MCP tool and writes it to disk.
// Usage: node tools/fetch-html.cjs <fileResourceName> <outPath>
const fs = require('fs');
const dns = require('dns');
const KEY = fs.readFileSync('D:/Software/.claude/stitch-headers.txt', 'utf8')
  .split('\n').find((l) => l.startsWith('X-Goog-Api-Key')).split(':').slice(1).join(':').trim();
const orig = dns.lookup.bind(dns);
dns.lookup = function (h, o, cb) {
  if (typeof o === 'function') { cb = o; o = {}; }
  if (String(h).toLowerCase() === 'stitch.googleapis.com') {
    return process.nextTick(() => (o && o.all)
      ? cb(null, [{ address: '64.233.189.133', family: 4 }])
      : cb(null, '64.233.189.133', 4));
  }
  return orig(h, o, cb);
};
let id = 0;
async function rpc(method, params, sessionId) {
  const headers = { 'X-Goog-Api-Key': KEY, 'Content-Type': 'application/json', Accept: 'application/json, text/event-stream' };
  if (sessionId) headers['mcp-session-id'] = sessionId;
  const res = await fetch('https://stitch.googleapis.com/mcp', { method: 'POST', headers, body: JSON.stringify({ jsonrpc: '2.0', id: ++id, method, params }) });
  const sid = res.headers.get('mcp-session-id') || sessionId;
  const text = await res.text();
  const dl = text.split('\n').filter((l) => l.startsWith('data:'));
  const body = dl.length ? dl.map((l) => l.slice(5).trim()).join('\n') : text;
  return { sid, json: JSON.parse(body) };
}
(async () => {
  const [, , name, out] = process.argv;
  const init = await rpc('initialize', { protocolVersion: '2024-11-05', capabilities: {}, clientInfo: { name: 'w', version: '1' } });
  const sid = init.sid;
  await fetch('https://stitch.googleapis.com/mcp', { method: 'POST', headers: { 'X-Goog-Api-Key': KEY, 'Content-Type': 'application/json', Accept: 'application/json, text/event-stream', 'mcp-session-id': sid }, body: JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) });
  const r = await rpc('tools/call', { name: 'download_file', arguments: { name } }, sid);
  const inner = JSON.parse(r.json.result.content[0].text);
  const html = inner.html || inner.code || '';
  fs.writeFileSync(out, html, 'utf8');
  console.log('saved', out, html.length, 'chars');
})().catch((e) => { console.error('FATAL', e.message); process.exit(1); });
