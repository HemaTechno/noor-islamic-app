import * as Notifications from 'expo-notifications';
import * as Location from 'expo-location';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Coordinates, CalculationMethod, PrayerTimes } from 'adhan';
import { Coords } from './location';
import { nativeSchedule } from './native';

export const PRAYER_NAMES: Record<string, string> = {
  fajr: 'الفجر', sunrise: 'الشروق', dhuhr: 'الظهر', asr: 'العصر', maghrib: 'المغرب', isha: 'العشاء',
};
const ALERT_KEY = 'prayer-alerts-enabled';
const SOUND_KEY = 'adhan-sound';
const CITY_KEY = 'city-name';

export type SoundOption = { id: string; label: string; file: string | null };
export const SOUNDS: SoundOption[] = [
  { id: 'adhan_1', label: 'أذان ١', file: 'adhan_1.ogg' },
  { id: 'adhan_2', label: 'أذان ٢', file: 'adhan_2.ogg' },
  { id: 'adhan_3', label: 'أذان ٣', file: 'adhan_3.ogg' },
  { id: 'adhan_4', label: 'أذان ٤', file: 'adhan_4.mp3' },
  { id: 'default', label: 'نغمة عادية', file: null },
];
export async function getSoundId(): Promise<string> {
  return (await AsyncStorage.getItem(SOUND_KEY)) || 'adhan_1';
}
export async function setSoundId(id: string, coords: Coords) {
  await AsyncStorage.setItem(SOUND_KEY, id);
  await schedulePrayerAlerts(coords);
}
export async function alertsEnabled(): Promise<boolean> {
  return (await AsyncStorage.getItem(ALERT_KEY)) !== 'off';
}
export async function setAlertsEnabled(on: boolean, coords: Coords) {
  await AsyncStorage.setItem(ALERT_KEY, on ? 'on' : 'off');
  await schedulePrayerAlerts(coords);
}

export function hijriText(d: Date) {
  try {
    return new Intl.DateTimeFormat('ar-SA-u-ca-islamic', { day: 'numeric', month: 'long' }).format(d);
  } catch { return ''; }
}

async function resolveCity(c: Coords): Promise<string> {
  try {
    const r = await Location.reverseGeocodeAsync(c);
    const x = r[0];
    const name = x?.city || x?.subregion || x?.region || '';
    if (name) { await AsyncStorage.setItem(CITY_KEY, name); return name; }
  } catch {}
  return (await AsyncStorage.getItem(CITY_KEY)) || '';
}

const pad = (n: number) => String(n).padStart(2, '0');

/** Computes 7 days of prayer times offline and hands them to the native alarm/notification/widget layer. */
export async function schedulePrayerAlerts(coords: Coords): Promise<boolean> {
  try {
    const enabled = await alertsEnabled();
    if (enabled) {
      let perm = await Notifications.getPermissionsAsync();
      if (!perm.granted) perm = await Notifications.requestPermissionsAsync();
    }
    const sound = await getSoundId();
    const city = await resolveCity(coords);
    const params = CalculationMethod.Egyptian();
    const c = new Coordinates(coords.latitude, coords.longitude);
    const entries: any[] = [];
    for (let d = 0; d < 8; d++) {
      const day = new Date();
      day.setDate(day.getDate() + d);
      const t = new PrayerTimes(c, day, params);
      const dayKey = `${day.getFullYear()}-${pad(day.getMonth() + 1)}-${pad(day.getDate())}`;
      const h = hijriText(day);
      for (const k of ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'] as const) {
        entries.push({ k, n: PRAYER_NAMES[k], t: t[k].getTime(), alert: k !== 'sunrise', day: dayKey, hijri: h });
      }
    }
    nativeSchedule(JSON.stringify({ enabled, sound, city, entries }));
    return true;
  } catch {
    return false;
  }
}
