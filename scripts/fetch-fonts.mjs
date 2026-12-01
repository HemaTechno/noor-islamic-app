// Downloads Amiri Quran (SIL Open Font License) once at build time for the Mushaf page view.
import { writeFileSync, mkdirSync } from 'node:fs';
mkdirSync('assets/fonts', { recursive: true });
const res = await fetch('https://raw.githubusercontent.com/google/fonts/main/ofl/amiriquran/AmiriQuran-Regular.ttf');
if (!res.ok) throw new Error('font download failed: ' + res.status);
writeFileSync('assets/fonts/AmiriQuran.ttf', Buffer.from(await res.arrayBuffer()));
console.log('font saved');

// UI font: IBM Plex Sans Arabic (SIL Open Font License), regular + semibold.
for (const [file, out] of [['IBMPlexSansArabic-Regular', 'UIReg'], ['IBMPlexSansArabic-SemiBold', 'UIBold']]) {
  const r = await fetch(`https://raw.githubusercontent.com/google/fonts/main/ofl/ibmplexsansarabic/${file}.ttf`);
  if (!r.ok) throw new Error('ui font download failed: ' + r.status);
  writeFileSync(`assets/fonts/${out}.ttf`, Buffer.from(await r.arrayBuffer()));
  console.log(out, 'saved');
}
