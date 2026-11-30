// Rebuilds the user's own adhan mp3 files from base64 chunks committed in assets/b64 (binary uploads are not possible from the web editor).
import { readdirSync, readFileSync, writeFileSync, mkdirSync } from 'node:fs';
mkdirSync('assets/sounds', { recursive: true });
const files = readdirSync('assets/b64').sort();
const groups = {};
for (const f of files) {
  const m = f.match(/^(adhan_\d+)\.(\w+)$/);
  if (!m) continue;
  (groups[m[1]] ||= []).push(f);
}
for (const [name, parts] of Object.entries(groups)) {
  const b64 = parts.sort().map((f) => readFileSync('assets/b64/' + f, 'utf8').trim()).join('');
  const buf = Buffer.from(b64, 'base64');
  writeFileSync(`assets/sounds/${name}.mp3`, buf);
  console.log(name, buf.length, 'bytes');
}
