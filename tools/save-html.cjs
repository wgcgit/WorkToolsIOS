// Downloads a Stitch screen's HTML code to disk.
// Usage: node tools/save-html.cjs <fileResourceName> <outPath>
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
(async () => {
  const [, , name, out] = process.argv;
  const res = await fetch(`https://stitch.googleapis.com/v1/${name}:download`, { headers: { 'X-Goog-Api-Key': KEY } });
  const raw = await res.text();
  let body = raw;
  try { const j = JSON.parse(raw); if (j.dataString) body = Buffer.from(j.dataString, 'base64').toString('utf8'); } catch {}
  fs.writeFileSync(out, body);
  console.log('saved', out, body.length, 'chars');
})();
