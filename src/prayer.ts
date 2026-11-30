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
