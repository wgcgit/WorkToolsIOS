// Runs a batch of Stitch MCP calls SEQUENTIALLY in one session.
//
// Stitch's generate_screen_from_text / edit_screens cannot run concurrently —
// parallel calls create the screen resource but it never lands on the canvas.
// This driver keeps one MCP session and issues the calls one at a time.
//
// Usage: node tools/stitch-batch.cjs <batchFile.json>
// Batch file: { "PROJECT": "...", "DESIGN_SYSTEM": "assets/...",
//                "steps": [ { "tool": "...", "args": {...}, "save": { "screenshot": "path.png" } } ] }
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

async function download(fileName, out) {
  const res = await fetch(`https://stitch.googleapis.com/v1/${fileName}:download`, { headers: { 'X-Goog-Api-Key': KEY } });
  const raw = await res.text();
  let buf;
  try { const j = JSON.parse(raw); buf = j.dataString ? Buffer.from(j.dataString, 'base64') : Buffer.from(raw, 'binary'); }
  catch { buf = Buffer.from(raw, 'binary'); }
  fs.writeFileSync(out, buf);
  return buf.length;
}

(async () => {
  const batch = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
  const init = await rpc('initialize', { protocolVersion: '2024-11-05', capabilities: {}, clientInfo: { name: 'worktools-ios', version: '1' } });
  const sid = init.sid;
  await fetch('https://stitch.googleapis.com/mcp', { method: 'POST', headers: { 'X-Goog-Api-Key': KEY, 'Content-Type': 'application/json', Accept: 'application/json, text/event-stream', 'mcp-session-id': sid }, body: JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) });

  for (const step of batch.steps) {
    process.stdout.write(`>> ${step.tool} ... `);
    const r = await rpc('tools/call', { name: step.tool, arguments: step.args }, sid);
    const err = r.json.result?.isError || r.json.error;
    if (err) { console.log('ERROR:', (r.json.result?.content?.[0]?.text || '').slice(0, 300)); continue; }
    const sc = r.json.result?.structuredContent?.outputComponents?.[0]?.design?.screens?.[0];
    const out = { title: sc?.title, id: sc?.id, name: sc?.name };
    if (sc?.screenshot && step.save?.screenshot) {
      out.bytes = await download(sc.screenshot.name, step.save.screenshot);
      out.screenshotName = sc.screenshot.name;
    }
    if (sc?.htmlCode?.name) {
      out.htmlName = sc.htmlCode.name;
      if (step.save?.html) {
        const d = await rpc('tools/call', { name: 'download_file', arguments: { name: sc.htmlCode.name } }, sid);
        const inner = JSON.parse(d.json.result.content[0].text);
        fs.writeFileSync(step.save.html, inner.html || inner.code || '', 'utf8');
      }
    }
    console.log(JSON.stringify(out));
  }
})().catch((e) => { console.error('FATAL', e.message); process.exit(1); });
