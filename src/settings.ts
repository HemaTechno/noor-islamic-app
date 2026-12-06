import AsyncStorage from '@react-native-async-storage/async-storage';

export type PrayerKey = 'fajr' | 'sunrise' | 'dhuhr' | 'asr' | 'maghrib' | 'isha';
export const PRAYER_KEYS: PrayerKey[] = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];

export type WidgetCfg = { bg: string; alpha: number; radius: number; text: string; accent: string; showCity: boolean; showHijri: boolean; photo?: string | null; photoZoom?: number; photoX?: number; photoY?: number; iconStyle?: "accent" | "text" | "none"; auto?: boolean; font?: "almarai" | "ruqaa" | "amiri" };

export type Reminders = {
  salawat: { on: boolean; everyMin: number; from: number; to: number }; // from/to hours (0-23)
  morning: { on: boolean; hour: number; minute: number };
  evening: { on: boolean; hour: number; minute: number };
  sleep: { on: boolean; hour: number; minute: number };
  kahf: { on: boolean; hour: number; minute: number };
  khatma: { on: boolean; hour: number; minute: number };
  istighfar: { on: boolean; everyMin: number };
  sunnahFast: { on: boolean };
};

export type DhikrAudioItem = { id: string; on: boolean; everyMin: number; loud: boolean };
export const DHIKR_CLIPS: { id: string; text: string; clip: string }[] = [
  { id: 'salli', text: 'صلِّ على محمد', clip: 'dhikr_1' },
  { id: 'tasbih', text: 'سبحان الله والحمد لله والله أكبر', clip: 'dhikr_2' },
  { id: 'zikr3', text: 'إن الله وملائكته يصلون على النبي', clip: 'dhikr_3' },
];

export type Settings = {
  theme: string;
  themeV5?: boolean;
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
  customSounds: [],
  method: 'Egyptian',
  madhab: 'shafi',
  adjust: { fajr: 0, sunrise: 0, dhuhr: 0, asr: 0, maghrib: 0, isha: 0 },
  alert: { fajr: true, sunrise: false, dhuhr: true, asr: true, maghrib: true, isha: true },
  sound: { fajr: 'adhan_9', sunrise: 'default', dhuhr: 'adhan_9', asr: 'adhan_9', maghrib: 'adhan_9', isha: 'adhan_9' },
  iqamaSound: false,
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
  widget: { bg: '#0F1D3A', alpha: 235, radius: 28, text: '#FFFFFF', accent: '#4FE3BF', showCity: true, showHijri: true, auto: true, font: 'almarai' },
  reminders: {
    salawat: { on: false, everyMin: 60, from: 8, to: 22 },
    morning: { on: true, hour: 5, minute: 30 },
    evening: { on: true, hour: 17, minute: 0 },
    sleep: { on: false, hour: 22, minute: 30 },
    kahf: { on: true, hour: 10, minute: 0 },
    khatma: { on: false, hour: 20, minute: 0 },
    istighfar: { on: false, everyMin: 120 },
    sunnahFast: { on: true },
  },
};

const KEY = 'settings-v4';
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
  try {
    const raw = await AsyncStorage.getItem(KEY);
    const parsed = raw ? JSON.parse(raw) : null;
    cache = parsed ? merge(DEFAULTS, parsed) : DEFAULTS;
    if (parsed && !parsed.widgetV2) { cache = { ...cache!, widget: { ...cache!.widget, alpha: Math.min(cache!.widget.alpha, 215) }, widgetV2: true } as any; AsyncStorage.setItem(KEY, JSON.stringify(cache)); }
    if (parsed && !parsed.themeV5) { cache = { ...cache!, theme: 'nest', themeV5: true }; AsyncStorage.setItem(KEY, JSON.stringify(cache)); }
  } catch { cache = DEFAULTS; }
  return cache!;
}

export function getSettingsSync(): Settings { return cache || DEFAULTS; }

export async function updateSettings(patch: (s: Settings) => Settings | void): Promise<Settings> {
  const cur = JSON.parse(JSON.stringify(await loadSettings())) as Settings;
  const next = (patch(cur) as Settings | undefined) || cur;
  cache = next;
  await AsyncStorage.setItem(KEY, JSON.stringify(next));
  listeners.forEach((l) => l(next));
  return next;
}

export function onSettings(l: (s: Settings) => void) { listeners.add(l); return () => { listeners.delete(l); }; }
