// Downloads the bundled dhikr clips (Freesound, Creative Commons 0 / public domain),
// generates a short success chime, and registers them so they land in res/raw.
import { writeFileSync, mkdirSync, readFileSync } from 'node:fs';

const CLIPS = [
  ['dhikr_1', 'https://cdn.freesound.org/previews/788/788913_16918854-lq.mp3'], // لا إله إلا الله محمد رسول الله
  ['dhikr_2', 'https://cdn.freesound.org/previews/788/788914_16918854-lq.mp3'], // سبحان الله وبحمده
  ['dhikr_3', 'https://cdn.freesound.org/previews/788/788917_16918854-lq.mp3'], // صلِّ على محمد
  ['dhikr_4', 'https://cdn.freesound.org/previews/788/788916_16918854-lq.mp3'], // صلى الله عليه وسلم
  ['dhikr_5', 'https://cdn.freesound.org/previews/788/788911_16918854-lq.mp3'], // لا تنس ذكر الله
  ['dhikr_6', 'https://cdn.freesound.org/previews/788/788910_16918854-lq.mp3'], // الله هو
];

mkdirSync('assets/sounds', { recursive: true });
const ok = [];
for (const [name, url] of CLIPS) {
  try {
    const r = await fetch(url);
    if (!r.ok) { console.log('skip', name, r.status); continue; }
    const buf = Buffer.from(await r.arrayBuffer());
    if (buf.length < 2000) { console.log('skip', name, 'too small'); continue; }
    writeFileSync(`assets/sounds/${name}.mp3`, buf);
    ok.push(name);
    console.log(name, buf.length, 'bytes');
  } catch (e) {
    console.log('fail', name, String(e && e.message || e));
  }
}

// The user's own recording replaces the stock clip for صلّ على محمد (dhikr_3).
try {
  const b = readFileSync('scripts/salli-voice.b64.txt', 'utf8').trim();
  writeFileSync('assets/sounds/dhikr_3.mp3', Buffer.from(b, 'base64'));
  if (!ok.includes('dhikr_3')) ok.push('dhikr_3');
  console.log('dhikr_3 = user voice');
} catch (e) { console.log('no user voice', String(e && e.message || e)); }

// Short two-note success chime, generated here so no binary has to be committed.
function writeChime(path) {
  const sr = 22050;
  const dur = 0.52;
  const n = Math.floor(sr * dur);
  const buf = Buffer.alloc(44 + n * 2);
  buf.write('RIFF', 0);
  buf.writeUInt32LE(36 + n * 2, 4);
  buf.write('WAVE', 8);
  buf.write('fmt ', 12);
  buf.writeUInt32LE(16, 16);
  buf.writeUInt16LE(1, 20);
  buf.writeUInt16LE(1, 22);
  buf.writeUInt32LE(sr, 24);
  buf.writeUInt32LE(sr * 2, 28);
  buf.writeUInt16LE(2, 32);
  buf.writeUInt16LE(16, 34);
  buf.write('data', 36);
  buf.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const t = i / sr;
    const env = Math.min(1, t / 0.015) * Math.pow(Math.max(0, 1 - t / dur), 2.2);
    const f = t < 0.16 ? 659.25 : 987.77;
    const s = Math.sin(2 * Math.PI * f * t) * 0.3 + Math.sin(2 * Math.PI * f * 2 * t) * 0.09;
    const v = Math.max(-32000, Math.min(32000, Math.round(s * env * 32000)));
    buf.writeInt16LE(v, 44 + i * 2);
  }
  writeFileSync(path, buf);
  console.log('success.wav', buf.length, 'bytes');
}
writeChime('assets/sounds/success.wav');
ok.push('success');

const app = JSON.parse(readFileSync('app.json', 'utf8'));
const plugin = app.expo.plugins.find((p) => Array.isArray(p) && p[0] === 'expo-notifications');
if (plugin) {
  for (const name of ok) {
    const ext = name === 'success' ? 'wav' : 'mp3';
    const rel = `./assets/sounds/${name}.${ext}`;
    if (!plugin[1].sounds.includes(rel)) plugin[1].sounds.push(rel);
  }
  writeFileSync('app.json', JSON.stringify(app, null, 2) + '\n');
}
