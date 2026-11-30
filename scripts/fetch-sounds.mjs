// Downloads freely licensed adhan recordings (Wikimedia Commons) at build time.
// Licenses: adhan_1 CC0 (Aishatu98), adhan_2 CC0 (Adam-synagda),
// adhan_3 CC BY-SA 4.0 (Andrewler), adhan_4 CC BY-SA 4.0 (Aaqib Azeez / Atcovi).
import { writeFileSync, mkdirSync } from 'node:fs';

const FILES = {
  'adhan_1.ogg': 'https://upload.wikimedia.org/wikipedia/commons/e/e7/Adhan.ogg',
  'adhan_2.ogg': 'https://upload.wikimedia.org/wikipedia/commons/b/b0/Beautiful_adhan.ogg',
  'adhan_3.ogg': 'https://upload.wikimedia.org/wikipedia/commons/8/86/Azan.ogg',
  'adhan_4.mp3': 'https://upload.wikimedia.org/wikipedia/commons/7/7d/The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3',
};
mkdirSync('assets/sounds', { recursive: true });
for (const [name, url] of Object.entries(FILES)) {
  const res = await fetch(url, { headers: { 'User-Agent': 'BaseeraApp/1.0 (build script; https://github.com/HemaTechno)' } });
  if (!res.ok) throw new Error(`${name}: HTTP ${res.status}`);
  const buf = Buffer.from(await res.arrayBuffer());
  writeFileSync('assets/sounds/' + name, buf);
  console.log(name, buf.length);
}
