import { Coordinates, CalculationMethod, CalculationParameters, Madhab, PrayerTimes, SunnahTimes } from 'adhan';
import { Coords } from './location';
import { PrayerKey, Settings } from './settings';

export const PRAYER_NAMES: Record<string, string> = {
  fajr: 'الفجر', sunrise: 'الشروق', dhuhr: 'الظهر', asr: 'العصر', maghrib: 'المغرب', isha: 'العشاء',
};

export const METHODS: { id: string; label: string }[] = [
  { id: 'Egyptian', label: 'الهيئة المصرية العامة للمساحة' },
  { id: 'MuslimWorldLeague', label: 'رابطة العالم الإسلامي' },
  { id: 'UmmAlQura', label: 'أم القرى (مكة)' },
  { id: 'Karachi', label: 'جامعة العلوم الإسلامية كراتشي' },
  { id: 'Dubai', label: 'دبي' },
  { id: 'Qatar', label: 'قطر' },
  { id: 'Kuwait', label: 'الكويت' },
  { id: 'NorthAmerica', label: 'أمريكا الشمالية (ISNA)' },
  { id: 'Turkey', label: 'تركيا (ديانت)' },
  { id: 'Singapore', label: 'سنغافورة' },
  { id: 'MoonsightingCommittee', label: 'لجنة رؤية الهلال' },
];

function params(s: Settings): CalculationParameters {
  const f = (CalculationMethod as any)[s.method] || CalculationMethod.Egyptian;
  const p: CalculationParameters = f.call(CalculationMethod);
  p.madhab = s.madhab === 'hanafi' ? Madhab.Hanafi : Madhab.Shafi;
  (p as any).adjustments = { ...(p as any).adjustments, ...s.adjust };
  return p;
}

export type Day = Record<PrayerKey, Date> & { midnight: Date; lastThird: Date };

export function computeDay(c: Coords, date: Date, s: Settings): Day {
  const co = new Coordinates(c.latitude, c.longitude);
  const t = new PrayerTimes(co, date, params(s));
  const sun = new SunnahTimes(t);
  return {
    fajr: t.fajr, sunrise: t.sunrise, dhuhr: t.dhuhr, asr: t.asr, maghrib: t.maghrib, isha: t.isha,
    midnight: sun.middleOfTheNight, lastThird: sun.lastThirdOfTheNight,
  };
}

export function fmtTime(d: Date) {
  return d.toLocaleTimeString('ar-EG', { hour: 'numeric', minute: '2-digit', hour12: true });
}

export function hijriText(d: Date, withYear = false) {
  try {
    return new Intl.DateTimeFormat('ar-SA-u-ca-islamic', { day: 'numeric', month: 'long', ...(withYear ? { year: 'numeric' } : {}) }).format(d);
  } catch { return ''; }
}

export type StreakStats = { cur: number; best: number; doneToday: number; week: { label: string; count: number; full: boolean; today: boolean }[] };

/** Streak over the saved "prayer-done" map: a day counts when all five fard prayers were confirmed. */
export function streakStats(done: Record<string, boolean>): StreakStats {
  const fard = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
  const counts: Record<string, number> = {};
  for (const key of Object.keys(done || {})) {
    const m = key.match(/^(\d+)-(\d+)-(\d+)-(.+)$/);
    if (!m || m[4] === 'sunrise') continue;
    const dk = `${m[1]}-${m[2]}-${m[3]}`;
    counts[dk] = (counts[dk] || 0) + (done[key] ? 1 : 0);
  }
  const full = new Set(Object.keys(counts).filter((dk) => counts[dk] >= fard.length));
  const toDate = (dk: string) => { const [y, mo, da] = dk.split('-').map(Number); return new Date(y, mo - 1, da); };
  const keyOf = (d: Date) => `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;
  const step = (dk: string, n: number) => { const d = toDate(dk); d.setDate(d.getDate() + n); return keyOf(d); };

  let cur = 0;
  let cursor = keyOf(new Date());
  if (!full.has(cursor)) cursor = step(cursor, -1);
  while (full.has(cursor)) { cur++; cursor = step(cursor, -1); }

  let best = 0;
  full.forEach((dk) => {
    if (full.has(step(dk, -1))) return;
    let n = 0, x = dk;
    while (full.has(x)) { n++; x = step(x, 1); }
    if (n > best) best = n;
  });

  const week: StreakStats['week'] = [];
  for (let i = 6; i >= 0; i--) {
    const d = new Date();
    d.setDate(d.getDate() - i);
    const dk = keyOf(d);
    week.push({ label: d.toLocaleDateString('ar-EG', { weekday: 'narrow' }), count: counts[dk] || 0, full: full.has(dk), today: i === 0 });
  }
  const todayKey = keyOf(new Date());
  return { cur, best: Math.max(best, cur), doneToday: counts[todayKey] || 0, week };
}
