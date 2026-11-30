import * as FileSystem from 'expo-file-system/legacy';
import AsyncStorage from '@react-native-async-storage/async-storage';

/** Full-surah recitations from the open Al Quran Cloud CDN (cdn.islamic.network). */
export type Reciter = { id: string; name: string; short: string };

export const RECITERS: Reciter[] = [
  { id: 'ar.alafasy', name: 'مشاري راشد العفاسي', short: 'العفاسي' },
  { id: 'ar.abdulbasitmurattal', name: 'عبد الباسط عبد الصمد (مرتّل)', short: 'عبد الباسط' },
  { id: 'ar.abdulbasitmujawwad', name: 'عبد الباسط عبد الصمد (مجوّد)', short: 'عبد الباسط مجوّد' },
  { id: 'ar.ahmedalajmi', name: 'أحمد بن علي العجمي', short: 'العجمي' },
  { id: 'ar.abdullahbasfar', name: 'عبد الله بصفر', short: 'بصفر' },
];

const BITRATE = 128;
const DIR = (FileSystem.documentDirectory || '') + 'quran-audio/';

export const surahUrl = (reciter: string, n: number) =>
  `https://cdn.islamic.network/quran/audio-surah/${BITRATE}/${reciter}/${n}.mp3`;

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

export async function downloadSurah(reciter: string, n: number, onProgress?: (p: number) => void) {
  await ensureDir();
  const target = fileFor(reciter, n);
  try {
    const ex = await FileSystem.getInfoAsync(target);
    if (ex.exists) await FileSystem.deleteAsync(target, { idempotent: true });
  } catch {}
  const job = FileSystem.createDownloadResumable(surahUrl(reciter, n), target, {}, (p) => {
    if (p.totalBytesExpectedToWrite > 0) onProgress?.(p.totalBytesWritten / p.totalBytesExpectedToWrite);
  });
  const res = await job.downloadAsync();
  if (!res || !res.uri) throw new Error('download failed');
  return res.uri;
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
