// Downloads the bundled dhikr clips (Freesound, Creative Commons 0 / public domain)
// and registers them so expo-notifications copies them into res/raw.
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

const app = JSON.parse(readFileSync('app.json', 'utf8'));
const plugin = app.expo.plugins.find((p) => Array.isArray(p) && p[0] === 'expo-notifications');
if (plugin) {
  for (const name of ok) {
    const rel = `./assets/sounds/${name}.mp3`;
    if (!plugin[1].sounds.includes(rel)) plugin[1].sounds.push(rel);
  }
  writeFileSync('app.json', JSON.stringify(app, null, 2) + '\n');
}
