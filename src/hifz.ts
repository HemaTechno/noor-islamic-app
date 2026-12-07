// Memorisation record, offline in AsyncStorage. A take is only recorded when it was a real test,
// and an ayah only becomes "متقنة" after two clean takes on two different days.
import AsyncStorage from '@react-native-async-storage/async-storage';

export type AyahStatus = 'mutqan' | 'review' | 'unread';
export type Row = { ayah: number; status: AyahStatus; right: number; total: number };
export type Take = { surah: number; from: number; to: number; at: number; rows: Row[] };
export type Card = { surah: number; ayah: number; due: number; streak: number; last: number; days: string[] };
type Store = { cards: Record<string, Card>; takes: Take[] };

const KEY = 'hifz-v1';
const DAY = 86400000;
// days until the next revision after the 1st, 2nd, 3rd... clean take
const INTERVALS = [1, 3, 7, 30];
const dayKey = (t: number) => new Date(t).toISOString().slice(0, 10);
const id = (surah: number, ayah: number) => surah + ':' + ayah;

let cache: Store | null = null;

async function load(): Promise<Store> {
  if (cache) return cache;
  let s: Store = { cards: {}, takes: [] };
  try {
    const v = await AsyncStorage.getItem(KEY);
    if (v) {
      const o = JSON.parse(v);
      if (o && typeof o === 'object') s = { cards: o.cards || {}, takes: Array.isArray(o.takes) ? o.takes : [] };
    }
  } catch {}
  cache = s;
  return s;
}

async function save(s: Store) {
  cache = s;
  try { await AsyncStorage.setItem(KEY, JSON.stringify(s)); } catch {}
}

/** Save a finished test. Unread ayahs are left as they were: he did not recite them, so nothing is proven either way. */
export async function recordTake(t: Take): Promise<void> {
  const s = await load();
  s.takes.push(t);
  if (s.takes.length > 300) s.takes = s.takes.slice(-300);
  for (const r of t.rows) {
    if (r.status === 'unread') continue;
    const k = id(t.surah, r.ayah);
    const c: Card = s.cards[k] || { surah: t.surah, ayah: r.ayah, due: t.at, streak: 0, last: 0, days: [] };
    if (r.status === 'mutqan') {
      const d = dayKey(t.at);
      if (!c.days.includes(d)) { c.days.push(d); c.streak += 1; }
      c.last = t.at;
      c.due = t.at + INTERVALS[Math.min(c.streak - 1, INTERVALS.length - 1)] * DAY;
    } else {
      c.streak = 0;
      c.last = t.at;
      c.due = t.at + DAY;
    }
    s.cards[k] = c;
  }
  await save(s);
}

export type Summary = { mutqan: number; review: number; due: number; total: number };

/** mutqan = two clean takes on different days; due = ready for revision now. */
export async function summary(now = Date.now()): Promise<Summary> {
  const s = await load();
  let mutqan = 0, review = 0, due = 0;
  const all = Object.keys(s.cards).map((k) => s.cards[k]);
  for (const c of all) {
    if (c.streak >= 2) mutqan++; else review++;
    if (c.due <= now) due++;
  }
  return { mutqan, review, due, total: all.length };
}

/** The ayahs to revise now, oldest due first, from one surah so the range stays contiguous. */
export async function dueRange(now = Date.now(), limit = 12): Promise<{ surah: number; from: number; to: number; count: number } | null> {
  const s = await load();
  const due = Object.keys(s.cards).map((k) => s.cards[k]).filter((c) => c.due <= now).sort((a, b) => a.due - b.due);
  if (!due.length) return null;
  const surah = due[0].surah;
  const ayahs = due.filter((c) => c.surah === surah).map((c) => c.ayah).sort((a, b) => a - b);
  const from = ayahs[0];
  const to = ayahs[Math.min(ayahs.length, limit) - 1];
  return { surah, from, to, count: ayahs.length };
}

/** The next ayahs to memorise: straight after the last ayah recorded in this surah, `n` of them. */
export async function nextNew(surah: number, total: number, n = 3): Promise<{ from: number; to: number }> {
  const s = await load();
  let last = 0;
  for (const k of Object.keys(s.cards)) {
    const c = s.cards[k];
    if (c.surah === surah && c.ayah > last) last = c.ayah;
  }
  const from = Math.min(total, last + 1);
  const to = Math.min(total, from + n - 1);
  return { from, to };
}
