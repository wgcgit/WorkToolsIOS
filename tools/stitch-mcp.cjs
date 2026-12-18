// Minimal MCP-over-HTTP client for the Stitch server.
//
// Why not use the MCP bridge: the bridge works (verified), but the MCP server
// failed to connect at session start with a 30s timeout, so mcp__stitch__* tools
// are unavailable in this session. This script speaks the same JSON-RPC over
// Streamable HTTP directly, reusing the machine's DNS patch + API key header.
//
// Usage: node tools/stitch-mcp.cjs <method> [json-args]
//   node tools/stitch-mcp.cjs tools/list
//   node tools/stitch-mcp.cjs call {"name":"...","arguments":{...}}
const fs = require('fs');
const dns = require('dns');

const KEY = fs.readFileSync('D:/Software/.claude/stitch-headers.txt', 'utf8')
  .split('\n').find((l) => l.startsWith('X-Goog-Api-Key')).split(':').slice(1).join(':').trim();
const URL_ = 'https://stitch.googleapis.com/mcp';

const orig = dns.lookup.bind(dns);
dns.lookup = function (h, o, cb) {
  if (typeof o === 'function') { cb = o; o = {}; }
  if (String(h).toLowerCase() === 'stitch.googleapis.com') {
    const addr = '64.233.189.133';
    return process.nextTick(() => (o && o.all)
      ? cb(null, [{ address: addr, family: 4 }])
      : cb(null, addr, 4));
  }
  return orig(h, o, cb);
};

let id = 0;
async function rpc(method, params, sessionId) {
  const headers = {
    'X-Goog-Api-Key': KEY,
    'Content-Type': 'application/json',
    Accept: 'application/json, text/event-stream',
  };
  if (sessionId) headers['mcp-session-id'] = sessionId;
  const res = await fetch(URL_, {
    method: 'POST', headers,
    body: JSON.stringify({ jsonrpc: '2.0', id: ++id, method, params }),
  });
  const sid = res.headers.get('mcp-session-id') || sessionId;
  const text = await res.text();
  let body = text;
  const dataLines = text.split('\n').filter((l) => l.startsWith('data:'));
  if (dataLines.length) body = dataLines.map((l) => l.slice(5).trim()).join('\n');
  try { return { sid, json: JSON.parse(body) }; } catch { return { sid, json: { raw: body, status: res.status } }; }
}

function print(o) { console.log(JSON.stringify(o, null, 2)); }

(async () => {
  const [, , method, argsRaw] = process.argv;
  const init = await rpc('initialize', {
    protocolVersion: '2024-11-05', capabilities: {},
    clientInfo: { name: 'worktools-ios', version: '1.0.0' },
  });
  if (init.json.error) { print(init.json); process.exit(1); }
  const sid = init.sid;
  await fetch(URL_, { method: 'POST', headers: {
    'X-Goog-Api-Key': KEY, 'Content-Type': 'application/json',
    Accept: 'application/json, text/event-stream', 'mcp-session-id': sid,
  }, body: JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) });

  if (method === 'tools/list') {
    print((await rpc('tools/list', {}, sid)).json);
  } else if (method === 'call') {
    const args = JSON.parse(argsRaw || '{}');
    print((await rpc('tools/call', args, sid)).json);
  } else if (method === 'resources/list') {
    print((await rpc('resources/list', {}, sid)).json);
  } else {
    print((await rpc(method, JSON.parse(argsRaw || '{}'), sid)).json);
  }
})().catch((e) => { console.error('FATAL', e.message, e.cause && e.cause.message); process.exit(1); });
