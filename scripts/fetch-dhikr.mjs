// Rebuilds the user's own dhikr recordings from base64 chunks in assets/b64 (no network needed),
// generates a short success chime, and registers them so they land in res/raw.
import { writeFileSync, mkdirSync, readFileSync, readdirSync } from 'node:fs';

mkdirSync('assets/sounds', { recursive: true });
const groups = {};
for (const f of readdirSync('assets/b64').sort()) {
  const m = f.match(/^(dhikr_\d+)\.(\w+)$/);
  if (m) (groups[m[1]] ||= []).push(f);
}
const ok = [];
for (const [name, parts] of Object.entries(groups)) {
  const b64 = parts.sort().map((f) => readFileSync('assets/b64/' + f, 'utf8').trim()).join('');
  const buf = Buffer.from(b64, 'base64');
  writeFileSync(`assets/sounds/${name}.mp3`, buf);
  ok.push(name);
  console.log(name, buf.length, 'bytes');
}

function writeChime(path) {
  const sr = 22050, dur = 0.52, n = Math.floor(sr * dur);
  const buf = Buffer.alloc(44 + n * 2);
  buf.write('RIFF', 0); buf.writeUInt32LE(36 + n * 2, 4); buf.write('WAVE', 8); buf.write('fmt ', 12);
  buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20); buf.writeUInt16LE(1, 22); buf.writeUInt32LE(sr, 24);
  buf.writeUInt32LE(sr * 2, 28); buf.writeUInt16LE(2, 32); buf.writeUInt16LE(16, 34); buf.write('data', 36); buf.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const t = i / sr;
    const env = Math.min(1, t / 0.015) * Math.pow(Math.max(0, 1 - t / dur), 2.2);
    const f = t < 0.16 ? 659.25 : 987.77;
    const s = Math.sin(2 * Math.PI * f * t) * 0.3 + Math.sin(2 * Math.PI * f * 2 * t) * 0.09;
    buf.writeInt16LE(Math.max(-32000, Math.min(32000, Math.round(s * env * 32000))), 44 + i * 2);
  }
  writeFileSync(path, buf);
}
writeChime('assets/sounds/success.wav');
ok.push('success');

const app = JSON.parse(readFileSync('app.json', 'utf8'));
const plugin = app.expo.plugins.find((p) => Array.isArray(p) && p[0] === 'expo-notifications');
if (plugin) {
  for (const name of ok) {
    const rel = `./assets/sounds/${name}.${name === 'success' ? 'wav' : 'mp3'}`;
    if (!plugin[1].sounds.includes(rel)) plugin[1].sounds.push(rel);
  }
  writeFileSync('app.json', JSON.stringify(app, null, 2) + '\n');
}
console.log('sounds:', JSON.stringify(plugin && plugin[1].sounds));
