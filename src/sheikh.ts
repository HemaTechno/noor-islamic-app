// Verse-by-verse recitations from the Al Quran Cloud CDN, cached on the phone so they play offline.
import * as FileSystem from 'expo-file-system/legacy';
import AsyncStorage from '@react-native-async-storage/async-storage';

type Surah = { n: number; name: string; ayahs: string[] };
const QURAN: Surah[] = require('./data/quran.json');

/** ea = an EveryAyah folder (one file per ayah); full = a whole-surah file base (no ayah files exist for this reciter, so the whole surah plays). */
export type Sheikh = { id: string; name: string; ea?: string; full?: string };
export const SHEIKHS: Sheikh[] = [
  { id: 'ar.alafasy', name: 'مشاري العفاسي' },
  { id: 'ar.husary', name: 'محمود خليل الحصري' },
  { id: 'ar.minshawi', name: 'محمد صديق المنشاوي' },
  { id: 'ar.mahermuaiqly', name: 'ماهر المعيقلي' },
  { id: 'ar.hudhaify', name: 'علي الحذيفي' },
  { id: 'ar.shaatree', name: 'أبو بكر الشاطري' },
  { id: 'ar.ahmedajamy', name: 'أحمد العجمي' },
  { id: 'ar.muhammadayyoub', name: 'محمد أيوب' },
  { id: 'ea.dosari', name: 'ياسر الدوسري', ea: 'Yasser_Ad-Dussary_128kbps' },
  { id: 'mq.luhaidan', name: 'محمد اللحيدان', full: 'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/' },
];
const find = (id: string) => SHEIKHS.find((x) => x.id === id);
/** True when this reciter only has whole-surah files (playback starts at the top of the surah). */
export const isFull = (id: string) => !!find(id)?.full;
const p3 = (n: number) => String(n).padStart(3, '0');
const fullUrl = (id: string, surah: number) => `${find(id)!.full}${p3(surah)}.mp3`;
const fullFile = (id: string, surah: number) => `${BASE}${id}/s${surah}.mp3`;

const BASE = (FileSystem.documentDirectory || '') + 'tarteel-sheikh/';
const starts: number[] = [];
{ let c = 0; QURAN.forEach((s) => { starts.push(c); c += s.ayahs.length; }); }
/** Position of an ayah in the whole Quran, 1..6236, as the CDN numbers its files. */
export const globalAyah = (surah: number, ayah: number) => starts[surah - 1] + ayah;
const url = (id: string, g: number) => {
  const e = find(id)?.ea;
  if (e) { let sn = 1; for (let i = 0; i < starts.length; i++) if (starts[i] < g) sn = i + 1; return `https://everyayah.com/data/${e}/${p3(sn)}${p3(g - starts[sn - 1])}.mp3`; }
  return `https://cdn.islamic.network/quran/audio/128/${id}/${g}.mp3`;
};
const file = (id: string, g: number) => `${BASE}${id}/${g}.mp3`;

export const getSheikh = async () => {
  const v = await AsyncStorage.getItem('tarteel-sheikh');
  return v && SHEIKHS.some((x) => x.id === v) ? v : SHEIKHS[0].id;
};
export const setSheikh = (id: string) => AsyncStorage.setItem('tarteel-sheikh', id);

const okFile = async (p: string) => { try { const i = await FileSystem.getInfoAsync(p); return !!i.exists && ((i as any).size || 0) > 3000; } catch { return false; } };

/** How many ayahs of this surah are already on the phone for this sheikh. */
export async function savedCount(id: string, surah: number) {
  if (isFull(id)) return { have: (await okFile(fullFile(id, surah))) ? 1 : 0, total: 1 };
  const n = QURAN[surah - 1].ayahs.length; let c = 0;
  for (let a = 1; a <= n; a++) if (await okFile(file(id, globalAyah(surah, a)))) c++;
  return { have: c, total: n };
}

/** Size of the whole surah in bytes (the full-surah file is the same audio), 0 if unknown. */
export async function surahBytes(id: string, surah: number): Promise<number> {
  try {
    const r = await fetch(isFull(id) ? fullUrl(id, surah) : find(id)?.ea ? `https://cdn.islamic.network/quran/audio-surah/128/ar.alafasy/${surah}.mp3` : `https://cdn.islamic.network/quran/audio-surah/128/${id}/${surah}.mp3`, { method: 'HEAD' });
    const l = Number(r.headers.get('content-length') || 0);
    if (l > 0) return l;
  } catch {}
  return QURAN[surah - 1].ayahs.length * 110_000;
}

export async function downloadSurah(id: string, surah: number, onProgress: (done: number, total: number) => void, stop: () => boolean) {
  await FileSystem.makeDirectoryAsync(BASE + id, { intermediates: true }).catch(() => {});
  if (isFull(id)) {
    onProgress(0, 100);
    const job = FileSystem.createDownloadResumable(fullUrl(id, surah), fullFile(id, surah) + '.part', {}, (p) => { if (p.totalBytesExpectedToWrite > 0) onProgress(Math.round((p.totalBytesWritten / p.totalBytesExpectedToWrite) * 100), 100); if (stop()) job.pauseAsync().catch(() => {}); });
    try {
      const r = await job.downloadAsync();
      if (r && r.status === 200 && !stop()) { await FileSystem.moveAsync({ from: fullFile(id, surah) + '.part', to: fullFile(id, surah) }); return { done: 1, total: 1, failed: 0 }; }
    } catch {}
    await FileSystem.deleteAsync(fullFile(id, surah) + '.part', { idempotent: true }).catch(() => {});
    return { done: 0, total: 1, failed: stop() ? 0 : 1 };
  }
  const n = QURAN[surah - 1].ayahs.length; let done = 0;
  const todo: number[] = [];
  for (let a = 1; a <= n; a++) if (!(await okFile(file(id, globalAyah(surah, a))))) todo.push(a); else done++;
  onProgress(done, n);
  let next = 0, failed = 0;
  const worker = async () => {
    while (next < todo.length && !stop()) {
      const a = todo[next++]; const g = globalAyah(surah, a);
      try {
        const r = await FileSystem.downloadAsync(url(id, g), file(id, g));
        if (r.status !== 200 || !(await okFile(file(id, g)))) { failed++; await FileSystem.deleteAsync(file(id, g), { idempotent: true }).catch(() => {}); }
        else done++;
      } catch { failed++; await FileSystem.deleteAsync(file(id, g), { idempotent: true }).catch(() => {}); }
      onProgress(done, n);
    }
  };
  await Promise.all([worker(), worker(), worker()]);
  return { done, total: n, failed };
}

export async function deleteSurah(id: string, surah: number) {
  if (isFull(id)) { await FileSystem.deleteAsync(fullFile(id, surah), { idempotent: true }).catch(() => {}); return; }
  const n = QURAN[surah - 1].ayahs.length;
  for (let a = 1; a <= n; a++) await FileSystem.deleteAsync(file(id, globalAyah(surah, a)), { idempotent: true }).catch(() => {});
}

/** The local file when saved, otherwise the online address (needs internet). */
export async function playUri(id: string, surah: number, ayah: number): Promise<{ uri: string; local: boolean }> {
  if (isFull(id)) return (await okFile(fullFile(id, surah))) ? { uri: fullFile(id, surah), local: true } : { uri: fullUrl(id, surah), local: false };
  const g = globalAyah(surah, ayah);
  if (await okFile(file(id, g))) return { uri: file(id, g), local: true };
  return { uri: url(id, g), local: false };
}

// ---- the soft "wrong word" tone, made on the phone so no audio file ships ----
const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
function b64(bytes: Uint8Array) {
  let o = '';
  for (let i = 0; i < bytes.length; i += 3) {
    const a = bytes[i], b = bytes[i + 1], c = bytes[i + 2];
    o += B64[a >> 2] + B64[((a & 3) << 4) | ((b || 0) >> 4)] + (i + 1 < bytes.length ? B64[((b & 15) << 2) | ((c || 0) >> 6)] : '=') + (i + 2 < bytes.length ? B64[c & 63] : '=');
  }
  return o;
}
let tonePath = '';
export async function errTone(): Promise<string> {
  if (tonePath) return tonePath;
  const rate = 16000, secs = 0.22, n = Math.floor(rate * secs);
  const pcm = new Uint8Array(44 + n * 2); const dv = new DataView(pcm.buffer);
  const w = (o: number, s: string) => { for (let i = 0; i < s.length; i++) dv.setUint8(o + i, s.charCodeAt(i)); };
  w(0, 'RIFF'); dv.setUint32(4, 36 + n * 2, true); w(8, 'WAVE'); w(12, 'fmt '); dv.setUint32(16, 16, true); dv.setUint16(20, 1, true); dv.setUint16(22, 1, true);
  dv.setUint32(24, rate, true); dv.setUint32(28, rate * 2, true); dv.setUint16(32, 2, true); dv.setUint16(34, 16, true); w(36, 'data'); dv.setUint32(40, n * 2, true);
  for (let i = 0; i < n; i++) {
    const t = i / rate; const env = Math.min(1, t / 0.02) * Math.pow(1 - i / n, 1.6);
    const f = t < 0.1 ? 392 : 311; // two soft falling notes
    dv.setInt16(44 + i * 2, Math.round(Math.sin(2 * Math.PI * f * t) * env * 0.32 * 32767), true);
  }
  const p = (FileSystem.cacheDirectory || '') + 'tarteel-wrong.wav';
  await FileSystem.writeAsStringAsync(p, b64(pcm), { encoding: FileSystem.EncodingType.Base64 });
  tonePath = p;
  return p;
}
