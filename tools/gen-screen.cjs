// Generates one Stitch screen from a prompt file and saves its screenshot.
// Usage: node tools/gen-screen.cjs <promptFile> <outPng> [screenTitle]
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

const PROJECT = '16201920599506923031';
const DESIGN_SYSTEM = 'assets/700295776064751481';

let id = 0;
async function rpc(method, params, sessionId) {
  const headers = { 'X-Goog-Api-Key': KEY, 'Content-Type': 'application/json', Accept: 'application/json, text/event-stream' };
  if (sessionId) headers['mcp-session-id'] = sessionId;
  const res = await fetch('https://stitch.googleapis.com/mcp', {
    method: 'POST', headers,
    body: JSON.stringify({ jsonrpc: '2.0', id: ++id, method, params }),
  });
  const sid = res.headers.get('mcp-session-id') || sessionId;
  const text = await res.text();
  const dataLines = text.split('\n').filter((l) => l.startsWith('data:'));
  const body = dataLines.length ? dataLines.map((l) => l.slice(5).trim()).join('\n') : text;
  try { return { sid, json: JSON.parse(body) }; } catch { return { sid, json: { raw: body } }; }
}

async function download(name, out) {
  const res = await fetch(`https://stitch.googleapis.com/v1/${name}:download`, { headers: { 'X-Goog-Api-Key': KEY } });
  const raw = await res.text();
  let buf;
  try { const j = JSON.parse(raw); buf = j.dataString ? Buffer.from(j.dataString, 'base64') : Buffer.from(raw, 'binary'); }
  catch { buf = Buffer.from(raw, 'binary'); }
  fs.writeFileSync(out, buf);
  return buf.length;
}

(async () => {
  const [, , promptFile, outPng] = process.argv;
  const prompt = fs.readFileSync(promptFile, 'utf8');
  const init = await rpc('initialize', { protocolVersion: '2024-11-05', capabilities: {}, clientInfo: { name: 'worktools-ios', version: '1' } });
  const sid = init.sid;
  await fetch('https://stitch.googleapis.com/mcp', { method: 'POST', headers: { 'X-Goog-Api-Key': KEY, 'Content-Type': 'application/json', Accept: 'application/json, text/event-stream', 'mcp-session-id': sid }, body: JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) });

  const call = await rpc('tools/call', {
    name: 'generate_screen_from_text',
    arguments: { projectId: PROJECT, designSystem: DESIGN_SYSTEM, deviceType: 'MOBILE', modelId: 'GEMINI_3_8_FLASH', prompt },
  }, sid);
  const sc = call.json.result.structuredContent.outputComponents[0].design.screens[0];
  const size = await download(sc.screenshot.name, outPng);
  console.log(JSON.stringify({ ok: true, title: sc.title, id: sc.id, name: sc.name, out: outPng, bytes: size }));
})().catch((e) => { console.error('FATAL', e.message); process.exit(1); });
