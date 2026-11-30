// Downloads the full Quran (Uthmani text) once at build time so the app works offline.
import { writeFileSync, mkdirSync } from 'node:fs';

const res = await fetch('https://api.alquran.cloud/v1/quran/quran-uthmani');
if (!res.ok) throw new Error('Quran download failed: ' + res.status);
const json = await res.json();
const BASMALA = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';
const out = json.data.surahs.map((s) => {
  const ayahs = s.ayahs.map((a) => a.text);
  if (s.number !== 1 && s.number !== 9 && ayahs[0].startsWith(BASMALA)) {
    ayahs[0] = ayahs[0].slice(BASMALA.length).trim();
  }
  return { n: s.number, name: s.name, en: s.englishName, ayahs, pages: s.ayahs.map((a) => a.page), juz: s.ayahs.map((a) => a.juz) };
});
if (out.length !== 114) throw new Error('Unexpected surah count: ' + out.length);
mkdirSync('src/data', { recursive: true });
writeFileSync('src/data/quran.json', JSON.stringify(out));
console.log('Quran saved:', out.length, 'surahs');
