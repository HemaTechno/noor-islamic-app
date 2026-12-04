import * as FileSystem from 'expo-file-system/legacy';

type Surah = { n: number; name: string; ayahs: string[] };
const QURAN: Surah[] = require('./data/quran.json');

const DIR = (FileSystem.documentDirectory || '') + 'story-audio/';

/** The app's reciter ids, mapped to the Quran CDN's per-ayah editions. */
const EDITION: Record<string, string> = {
  'ar.alafasy': 'ar.alafasy',
  'ar.abdulbasitmurattal': 'ar.abdulbasitmurattal',
  'ar.abdulbasitmujawwad': 'ar.abdulbasitmujawwad',
  'ar.ahmedalajmi': 'ar.ahmedalajmi',
  'ar.abdullahbasfar': 'ar.abdullahbasfar',
  'mq.sudais': 'ar.abdurrahmaansudais',
  'mq.shuraim': 'ar.saoodshuraym',
  'mq.maher': 'ar.mahermuaiqly',
  'mq.husary': 'ar.husary',
  'mq.minshawi': 'ar.minshawi',
  'mq.hudhaify': 'ar.hudhaify',
  'mq.dosari': 'ar.yasseraldossari',
  'mq.qatami': 'ar.nasseralqatami',
  'mq.rifai': 'ar.hanirifai',
  'mq.abkar': 'ar.ibrahimakhbar',
  'mq.shatri': 'ar.shaatree',
  'mq.luhaidan': 'ar.muhammadalluhaidan',
  'mq.ayyub': 'ar.muhammadayyoub',
  'mq.jibreel': 'ar.muhammadjibreel',
};

/** The ayah's number counting from the start of the Quran, which is how the CDN names its files. */
const globalAyah = (surah: number, ayah: number) => {
  let n = 0;
  for (let i = 0; i < surah - 1 && i < QURAN.length; i++) n += QURAN[i].ayahs.length;
  return n + ayah;
};

async function ensureDir() {
  try {
    const i = await FileSystem.getInfoAsync(DIR);
    if (!i.exists) await FileSystem.makeDirectoryAsync(DIR, { intermediates: true });
  } catch {}
}

async function oneAyah(edition: string, surah: number, ayah: number): Promise<string | null> {
  const g = globalAyah(surah, ayah);
  const path = `${DIR}${edition}-${g}.mp3`;
  try {
    const info = await FileSystem.getInfoAsync(path);
    if (info.exists && ((info as any).size || 0) > 3000) return path;
  } catch {}
  const url = `https://cdn.islamic.network/quran/audio/128/${edition}/${g}.mp3`;
  try {
    const r = await FileSystem.downloadAsync(url, path);
    if (r.status === 200) {
      const info = await FileSystem.getInfoAsync(path);
      if (info.exists && ((info as any).size || 0) > 3000) return path;
    }
  } catch {}
  try { await FileSystem.deleteAsync(path, { idempotent: true }); } catch {}
  return null;
}

/**
 * The recitation for the chosen ayahs as one file, downloaded from the Quran CDN and kept on the phone.
 * Returns null when there is no connection or the CDN refuses that reciter right now.
 */
export async function storyAudio(reciter: string, surah: number, from: number, to: number): Promise<string | null> {
  const edition = EDITION[reciter];
  if (!edition) return null;
  await ensureDir();
  const list: number[] = [];
  for (let a = Math.min(from, to); a <= Math.max(from, to) && list.length < 5; a++) list.push(a);
  if (list.length === 1) return oneAyah(edition, surah, list[0]);

  const parts: string[] = [];
  for (const a of list) {
    const p = await oneAyah(edition, surah, a);
    if (!p) return null;
    parts.push(p);
  }
  const out = `${DIR}${edition}-${surah}-${list[0]}-${list[list.length - 1]}.mp3`;
  try {
    const info = await FileSystem.getInfoAsync(out);
    if (info.exists && ((info as any).size || 0) > 3000) return out;
  } catch {}
  try {
    let b64 = '';
    for (const p of parts) b64 += await FileSystem.readAsStringAsync(p, { encoding: 'base64' as any });
    await FileSystem.writeAsStringAsync(out, b64, { encoding: 'base64' as any });
    return out;
  } catch {
    return null;
  }
}
