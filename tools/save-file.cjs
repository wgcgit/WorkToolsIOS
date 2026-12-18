// Saves a Stitch file (screenshot png / html) to disk.
// Usage: node tools/save-file.cjs <fileResourceName> <outPath>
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
  const res = await fetch(`https://stitch.googleapis.com/v1/${name}:download`, {
    headers: { 'X-Goog-Api-Key': KEY },
  });
  if (!res.ok) { console.error('HTTP', res.status, await res.text()); process.exit(1); }
  const raw = await res.text();
  // The endpoint returns either raw bytes or a JSON envelope {mimeType, dataString}.
  let buf;
  let mime = 'application/octet-stream';
  try {
    const j = JSON.parse(raw);
    if (j.dataString) {
      buf = Buffer.from(j.dataString, 'base64');
      mime = (j.imageMetadata && j.imageMetadata.mimeType) || mime;
    }
  } catch { /* not JSON -> raw bytes */ }
  if (!buf) buf = Buffer.from(raw, 'binary');
  fs.writeFileSync(out, buf);
  console.log('saved', out, buf.length, 'bytes', mime);
})();
