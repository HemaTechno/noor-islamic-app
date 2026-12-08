import AsyncStorage from '@react-native-async-storage/async-storage';
import { refreshWidgets } from './native';

export type PrayerKey = 'fajr' | 'sunrise' | 'dhuhr' | 'asr' | 'maghrib' | 'isha';
export const PRAYER_KEYS: PrayerKey[] = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];

export type WidgetCfg = { bg: string; alpha: number; radius: number; text: string; accent: string; showCity: boolean; showWeather?: boolean; showHijri: boolean; photo?: string | null; photoZoom?: number; photoX?: number; photoY?: number; iconStyle?: "accent" | "text" | "none"; auto?: boolean; font?: "almarai" | "ruqaa" | "amiri"; showGreg?: boolean; showIcons?: boolean; countdown?: boolean; highlight?: boolean; iconTint?: string; prayBg?: string; prayRadius?: number; markBg?: string; markRadius?: number; showDay?: boolean; rowOn?: Partial<Record<"fajr" | "dhuhr" | "asr" | "maghrib" | "isha", boolean>> };

export type Reminders = {
  salawat: { on: boolean; everyMin: number; from: number; to: number }; // from/to hours (0-23)
  morning: { on: boolean; hour: number; minute: number };
  evening: { on: boolean; hour: number; minute: number };
  sleep: { on: boolean; hour: number; minute: number };
  kahf: { on: boolean; hour: number; minute: number };
  khatma: { on: boolean; hour: number; minute: number };
  wird: { on: boolean; hour: number; minute: number };
  istighfar: { on: boolean; everyMin: number };
  sunnahFast: { on: boolean };
};

export type DhikrAudioItem = { id: string; on: boolean; everyMin: number; loud: boolean };
export const DHIKR_CLIPS: { id: string; text: string; clip: string }[] = [
  { id: 'salli', text: 'صلِّ على محمد', clip: 'dhikr_1' },
  { id: 'tasbih', text: 'سبحان الله والحمد لله والله أكبر', clip: 'dhikr_2' },
  { id: 'zikr3', text: 'إن الله وملائكته يصلون على النبي', clip: 'dhikr_3' },
];

/** How the home screen is laid out. The colour palette is separate (`theme`), so any shape works with any theme. */
export type HomeShape = 'ring' | 'list' | 'rail' | 'board' | 'split';

export type Settings = {
  theme: string;
  themeV5?: boolean;
  homeShape: HomeShape;
  customSounds: { id: string; label: string; uri: string }[];
  method: string;
  madhab: 'shafi' | 'hanafi';
  adjust: Record<PrayerKey, number>;
  alert: Record<PrayerKey, boolean>;
  sound: Record<PrayerKey, string>;
  preMin: number; // reminder before prayer, 0 = off
  iqamaMin: number; // legacy, unused
  iqamaSound: boolean; // play the iqama recording at the iqama time
  iqamaOn: boolean; // after the adhan: message + countdown to iqama, lock starts at iqama
  iqamaMins: Record<'fajr' | 'dhuhr' | 'asr' | 'maghrib' | 'isha', number>; // minutes after the adhan
  statusNotif: boolean;
  alertsOn: boolean;
  cityLang: "ar" | "en"; // language of the city name on the widget
  lock: boolean;
  lockMin: number; // the prayer question closes itself after this many minutes
  lockSnooze: number; // how many times it can be postponed
  dhikrAudio: DhikrAudioItem[];
  nudge: boolean; // repeat a reminder every 5 min after the adhan until the prayer is confirmed
  dndBypass?: boolean; // let the adhan notification through Do Not Disturb (per-app channel bypass only)
  widget: WidgetCfg;
  reminders: Reminders;
};

export const DEFAULTS: Settings = {
  theme: 'nest',
  themeV5: true,
  homeShape: 'ring',
  customSounds: [],
  method: 'Egyptian',
  madhab: 'shafi',
  adjust: { fajr: 0, sunrise: 0, dhuhr: 0, asr: 0, maghrib: 0, isha: 0 },
  alert: { fajr: true, sunrise: false, dhuhr: true, asr: true, maghrib: true, isha: true },
  sound: { fajr: 'adhan_9', sunrise: 'default', dhuhr: 'adhan_9', asr: 'adhan_9', maghrib: 'adhan_9', isha: 'adhan_9' },
  iqamaSound: true, // on by default: a fresh install plays the iqama without turning anything on
  preMin: 0,
  iqamaMin: 0,
  iqamaOn: true,
  iqamaMins: { fajr: 20, dhuhr: 15, asr: 15, maghrib: 10, isha: 15 },
  statusNotif: true,
  alertsOn: true,
  cityLang: 'ar',
  lock: false,
  lockMin: 10,
  lockSnooze: 2,
  dhikrAudio: DHIKR_CLIPS.map((c) => ({ id: c.id, on: false, everyMin: 60, loud: false })),
  nudge: true,
  dndBypass: true,
  widget: { bg: '#0F1D3A', alpha: 235, radius: 28, text: '#FFFFFF', accent: '#D9B36A', showCity: true, showWeather: true, showHijri: true, auto: true, font: 'almarai', showGreg: true, showIcons: true, countdown: true, highlight: true, rowOn: { fajr: true, dhuhr: true, asr: true, maghrib: true, isha: true }, prayBg: '#0B0B0E', prayRadius: 36, markBg: '#1B3560', markRadius: 34, showDay: true },
  reminders: {
    salawat: { on: false, everyMin: 60, from: 8, to: 22 },
    morning: { on: true, hour: 5, minute: 30 },
    evening: { on: true, hour: 17, minute: 0 },
    sleep: { on: false, hour: 22, minute: 30 },
    kahf: { on: true, hour: 10, minute: 0 },
    khatma: { on: false, hour: 20, minute: 0 },
    wird: { on: true, hour: 21, minute: 0 },
    istighfar: { on: false, everyMin: 120 },
    sunnahFast: { on: true },
  },
};

const KEY = 'settings-v4';
/** A second copy of the same data, so one bad write can never wipe the user's settings. */
const MIRROR = 'settings-mirror-v1';
/** Written only after settings were really stored, so a fresh install can be told apart from an unreadable one. */
const SAVED_AT = 'settings-saved-at';
const SCHEMA = 5;
/** The exact text we found before migrating it, kept once so a bad migration can always be undone by hand. */
const PRE = 'settings-pre-migration-v1';
let cache: Settings | null = null;
const listeners = new Set<(s: Settings) => void>();

function merge<T>(base: T, over: any): T {
  if (over === null || typeof over !== 'object' || Array.isArray(over)) return (over === undefined ? base : over) as T;
  const out: any = Array.isArray(base) ? [...(base as any)] : { ...(base as any) };
  for (const k of Object.keys(over)) out[k] = merge((base as any)?.[k], over[k]);
  return out;
}

export async function loadSettings(): Promise<Settings> {
  if (cache) return cache;
  let raw: string | null = null;
  try { raw = await AsyncStorage.getItem(KEY); } catch {}
  if (!raw) { try { raw = await AsyncStorage.getItem(MIRROR); } catch {} }
  let parsed: any = null;
  if (raw) {
    try { parsed = JSON.parse(raw); } catch {
      // keep the broken text instead of throwing it away, then try the mirror
      try { await AsyncStorage.setItem('settings-quarantine', raw); } catch {}
      try { const m = await AsyncStorage.getItem(MIRROR); if (m) parsed = JSON.parse(m); } catch {}
    }
  }
  if (!parsed || typeof parsed !== 'object') { cache = DEFAULTS; return cache!; }
  try {
    cache = merge(DEFAULTS, parsed);
    if (!parsed.widgetV2) { cache = { ...cache!, widget: { ...cache!.widget, alpha: Math.min(cache!.widget.alpha, 215) }, widgetV2: true } as any; }
    if (!parsed.widgetGold) { cache = { ...cache!, widget: { ...cache!.widget, accent: cache!.widget.accent === '#4FE3BF' ? '#D9B36A' : cache!.widget.accent }, widgetGold: true } as any; }
    if (!parsed.themeV5) { cache = { ...cache!, theme: 'nest', themeV5: true }; }
    const dirty = !parsed.widgetV2 || !parsed.widgetGold || !parsed.themeV5 || (parsed.schema || 0) < SCHEMA;
    if (dirty) {
      (cache as any).schema = SCHEMA;
      try {
        if (raw && !(await AsyncStorage.getItem(PRE))) await AsyncStorage.setItem(PRE, raw);
      } catch {}
      try { await AsyncStorage.setItem(KEY, JSON.stringify(cache)); await AsyncStorage.setItem(MIRROR, JSON.stringify(cache)); } catch {}
    }
  } catch { /* never overwrite what we could not read */ }
  return cache!;
}

/** True when this install really holds saved settings. Used to tell "new phone" apart from "could not read". */
export async function hasSavedData(): Promise<boolean> {
  try {
    if (await AsyncStorage.getItem(SAVED_AT)) return true;
    return !!(await AsyncStorage.getItem(KEY)) || !!(await AsyncStorage.getItem(MIRROR));
  } catch { return false; }
}

export function getSettingsSync(): Settings { return cache || DEFAULTS; }

export async function updateSettings(patch: (s: Settings) => Settings | void): Promise<Settings> {
  const cur = JSON.parse(JSON.stringify(await loadSettings())) as Settings;
  const next = (patch(cur) as Settings | undefined) || cur;
  cache = next;
  const json = JSON.stringify(next);
  try { await AsyncStorage.setItem(KEY, json); } catch {}
  try { await AsyncStorage.setItem(MIRROR, json); } catch {}
  try { await AsyncStorage.setItem(SAVED_AT, String(Date.now())); } catch {}
  try { refreshWidgets(); } catch {}
  listeners.forEach((l) => l(next));
  return next;
}

export function onSettings(l: (s: Settings) => void) { listeners.add(l); return () => { listeners.delete(l); }; }
