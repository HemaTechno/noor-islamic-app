import * as Notifications from 'expo-notifications';
import { Platform } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Coordinates, CalculationMethod, PrayerTimes } from 'adhan';
import { Coords } from './location';

export const PRAYER_NAMES: Record<string, string> = {
  fajr: 'الفجر', sunrise: 'الشروق', dhuhr: 'الظهر', asr: 'العصر', maghrib: 'المغرب', isha: 'العشاء',
};
const ALERT_KEY = 'prayer-alerts-enabled';
const SOUND_KEY = 'adhan-sound';

export type SoundOption = { id: string; label: string; file: string | null };
// file names match the sounds bundled by the expo-notifications plugin (res/raw)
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
const channelFor = (id: string) => `prayer-${id}`;

Notifications.setNotificationHandler({
  handleNotification: async () => ({
    shouldShowBanner: true,
    shouldShowList: true,
    shouldPlaySound: true,
    shouldSetBadge: false,
  }),
});

export async function alertsEnabled(): Promise<boolean> {
  return (await AsyncStorage.getItem(ALERT_KEY)) !== 'off';
}

export async function setAlertsEnabled(on: boolean, coords: Coords) {
  await AsyncStorage.setItem(ALERT_KEY, on ? 'on' : 'off');
  if (on) await schedulePrayerAlerts(coords);
  else await Notifications.cancelAllScheduledNotificationsAsync();
}

/** Schedules local notifications for the next 7 days. Works with no internet. */
export async function schedulePrayerAlerts(coords: Coords): Promise<boolean> {
  try {
    if (!(await alertsEnabled())) return false;
    let perm = await Notifications.getPermissionsAsync();
    if (!perm.granted) perm = await Notifications.requestPermissionsAsync();
    if (!perm.granted) return false;

    const soundId = await getSoundId();
    const opt = SOUNDS.find((x) => x.id === soundId) || SOUNDS[0];
    if (Platform.OS === 'android') {
      // a channel's sound cannot change after creation, so each adhan has its own channel
      for (const o of SOUNDS) {
        await Notifications.setNotificationChannelAsync(channelFor(o.id), {
          name: `مواقيت الصلاة (${o.label})`,
          importance: Notifications.AndroidImportance.MAX,
          sound: o.file ?? 'default',
          vibrationPattern: [0, 400, 200, 400],
          lockscreenVisibility: Notifications.AndroidNotificationVisibility.PUBLIC,
        });
      }
      await Notifications.setNotificationChannelAsync('next-prayer', {
        name: 'الصلاة القادمة',
        importance: Notifications.AndroidImportance.LOW,
        sound: null,
        showBadge: false,
      });
    }
    await Notifications.cancelAllScheduledNotificationsAsync();

    const params = CalculationMethod.Egyptian();
    const c = new Coordinates(coords.latitude, coords.longitude);
    const now = Date.now();
    for (let d = 0; d < 7; d++) {
      const day = new Date();
      day.setDate(day.getDate() + d);
      const t = new PrayerTimes(c, day, params);
      for (const k of ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] as const) {
        const when = t[k];
        if (when.getTime() <= now) continue;
        await Notifications.scheduleNotificationAsync({
          content: {
            title: `حان الآن موعد صلاة ${PRAYER_NAMES[k]}`,
            body: 'حيّ على الصلاة 🕌',
            sound: opt.file ?? 'default',
          },
          trigger: { type: Notifications.SchedulableTriggerInputTypes.DATE, date: when, channelId: channelFor(opt.id) },
        });
      }
    }
    return true;
  } catch {
    return false;
  }
}

/** Ongoing notification in the status bar showing the next prayer. Refreshed whenever the app opens. */
export async function showNextPrayerStatus(name: string, time: Date) {
  if (Platform.OS !== 'android') return;
  try {
    const t = time.toLocaleTimeString('ar-EG', { hour: '2-digit', minute: '2-digit' });
    await Notifications.scheduleNotificationAsync({
      identifier: 'next-prayer-status',
      content: {
        title: `الصلاة القادمة: ${name}`,
        body: `الساعة ${t}`,
        sticky: true,
        autoDismiss: false,
        sound: false,
      },
      trigger: { type: Notifications.SchedulableTriggerInputTypes.TIME_INTERVAL, seconds: 1, channelId: 'next-prayer' },
    });
  } catch {}
}
