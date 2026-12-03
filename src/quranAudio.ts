import * as FileSystem from 'expo-file-system/legacy';
import { downloadNotify, downloadClear, downloadCancelled, downloadResetCancel } from './native';
import AsyncStorage from '@react-native-async-storage/async-storage';

/** Full-surah recitations from the open Al Quran Cloud CDN (cdn.islamic.network). */
export type Reciter = { id: string; name: string; short: string; base?: string };
const MQ = 'https://cdn.mp3quran.net/audio/';

export const RECITERS: Reciter[] = [
  { id: 'ar.alafasy', name: 'مشاري راشد العفاسي', short: 'العفاسي' },
  { id: 'ar.abdulbasitmurattal', name: 'عبد الباسط عبد الصمد (مرتّل)', short: 'عبد الباسط' },
  { id: 'ar.abdulbasitmujawwad', name: 'عبد الباسط عبد الصمد (مجوّد)', short: 'عبد الباسط مجوّد' },
  { id: 'ar.ahmedalajmi', name: 'أحمد بن علي العجمي', short: 'العجمي' },
  { id: 'ar.abdullahbasfar', name: 'عبد الله بصفر', short: 'بصفر' },
  { id: 'mq.sudais', name: 'عبد الرحمن السديس', short: 'السديس', base: MQ + 'abdulrahman-sudais/r1/' },
  { id: 'mq.shuraim', name: 'سعود الشريم', short: 'الشريم', base: MQ + 'saud-shuraim/r1/' },
  { id: 'mq.maher', name: 'ماهر المعيقلي', short: 'ماهر المعيقلي', base: MQ + 'maher-muaiqly/r1/' },
  { id: 'mq.husary', name: 'محمود خليل الحصري', short: 'الحصري', base: MQ + 'mahmoud-husary/r1/' },
  { id: 'mq.minshawi', name: 'محمد صديق المنشاوي', short: 'المنشاوي', base: MQ + 'muhammad-minshawi/r1/' },
  { id: 'mq.hudhaify', name: 'علي الحذيفي', short: 'الحذيفي', base: MQ + 'ali-hudhaifi/r1/' },
  { id: 'mq.dosari', name: 'ياسر الدوسري', short: 'الدوسري', base: MQ + 'yasser-dosari/r1/' },
  { id: 'mq.qatami', name: 'ناصر القطامي', short: 'القطامي', base: MQ + 'nasser-qatami/r1/' },
  { id: 'mq.rifai', name: 'هاني الرفاعي', short: 'الرفاعي', base: MQ + 'hani-rifai/r1/' },
  { id: 'mq.abkar', name: 'إدريس أبكر', short: 'إدريس أبكر', base: MQ + 'idrees-abkar/r1/' },
  { id: 'mq.shatri', name: 'أبو بكر الشاطري', short: 'الشاطري', base: MQ + 'abubakr-shatri/r1/' },
  { id: 'mq.luhaidan', name: 'محمد اللحيدان', short: 'اللحيدان', base: MQ + 'muhammad-luhaidan/r1/' },
  { id: 'mq.ayyub', name: 'محمد أيوب', short: 'محمد أيوب', base: MQ + 'muhammad-ayyub/r1/' },
  { id: 'mq.jibreel', name: 'محمد جبريل', short: 'محمد جبريل', base: MQ + 'muhammad-jibreel/r1/' },
];

const BITRATE = 128;
const DIR = (FileSystem.documentDirectory || '') + 'quran-audio/';

export const surahUrl = (reciter: string, n: number) => {
  const r = RECITERS.find((x) => x.id === reciter);
  if (r && r.base) return `${r.base}${String(n).padStart(3, '0')}.mp3`;
  return `https://cdn.islamic.network/quran/audio-surah/${BITRATE}/${reciter}/${n}.mp3`;
};

export const fileFor = (reciter: string, n: number) => `${DIR}${reciter}-${n}.mp3`;

async function ensureDir() {
  try {
    const info = await FileSystem.getInfoAsync(DIR);
    if (!info.exists) await FileSystem.makeDirectoryAsync(DIR, { intermediates: true });
  } catch {}
}

export async function isDownloaded(reciter: string, n: number) {
  try {
    const i = await FileSystem.getInfoAsync(fileFor(reciter, n));
    return !!i.exists && ((i as any).size || 0) > 10000;
  } catch {
    return false;
  }
}

export async function downloadedList(reciter: string): Promise<number[]> {
  const out: number[] = [];
  try {
    await ensureDir();
    const names = await FileSystem.readDirectoryAsync(DIR);
    const pre = reciter + '-';
    names.forEach((f) => {
      if (f.indexOf(pre) === 0 && f.slice(-4) === '.mp3') {
        const n = parseInt(f.slice(pre.length, -4), 10);
        if (!isNaN(n)) out.push(n);
      }
    });
  } catch {}
  return out;
}

const active = new Map<number, FileSystem.DownloadResumable>();
const cancelled = new Set<number>();
/** Stops one running surah download and removes its partial file. */
export function cancelDownload(n: number) {
  const j = active.get(n);
  if (!j) return;
  cancelled.add(n);
  j.pauseAsync().catch(() => {});
}
export function cancelAllDownloads() { Array.from(active.keys()).forEach(cancelDownload); }

export async function downloadSurah(reciter: string, n: number, onProgress?: (p: number) => void) {
  await ensureDir();
  const target = fileFor(reciter, n);
  try {
    const ex = await FileSystem.getInfoAsync(target);
    if (ex.exists) await FileSystem.deleteAsync(target, { idempotent: true });
  } catch {}
  const job = FileSystem.createDownloadResumable(surahUrl(reciter, n), target, {}, (p) => {
    if (downloadCancelled()) { cancelDownload(n); return; }
    if (p.totalBytesExpectedToWrite > 0) onProgress?.(p.totalBytesWritten / p.totalBytesExpectedToWrite);
  });
  active.set(n, job);
  try {
    const res = await job.downloadAsync();
    if (!res || !res.uri || cancelled.has(n)) throw new Error('cancelled');
    return res.uri;
  } catch (e) {
    await FileSystem.deleteAsync(target, { idempotent: true }).catch(() => {});
    throw e;
  } finally {
    active.delete(n);
    cancelled.delete(n);
  }
}

export async function deleteSurah(reciter: string, n: number) {
  try {
    await FileSystem.deleteAsync(fileFor(reciter, n), { idempotent: true });
  } catch {}
}

export async function getReciter() {
  const v = await AsyncStorage.getItem('quran-audio-reciter');
  return v && RECITERS.some((r) => r.id === v) ? v : RECITERS[0].id;
}

export const setReciter = (id: string) => AsyncStorage.setItem('quran-audio-reciter', id);

/** Downloads every missing surah for a reciter, one after another. Returns how many were saved. */
export async function downloadAll(
  reciter: string,
  onProgress: (done: number, total: number) => void,
  cancelled: () => boolean,
): Promise<number> {
  const have = new Set(await downloadedList(reciter));
  const todo: number[] = [];
  for (let n = 1; n <= 114; n++) if (!have.has(n)) todo.push(n);
  let done = 0;
  downloadResetCancel();
  onProgress(0, todo.length);
  downloadNotify(`0 / ${todo.length}`, 0, todo.length);
  for (const n of todo) {
    if (cancelled() || downloadCancelled()) break;
    try { await downloadSurah(reciter, n); done++; } catch { await deleteSurah(reciter, n); }
    onProgress(done, todo.length);
    if (!(cancelled() || downloadCancelled())) downloadNotify(`${done} / ${todo.length}`, done, todo.length);
  }
  downloadClear();
  return done;
}
