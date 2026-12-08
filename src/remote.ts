import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Notifications from 'expo-notifications';

// Public repo that holds only config.json (banners, announcements, welcome message, latest version).
export const CONFIG_URL = 'https://baseera-config.vercel.app/config.json';
export const CONFIG_FALLBACK = 'https://raw.githubusercontent.com/HemaTechno/baseera-config/main/config.json';
const CACHE = 'remote-config';
const SEEN = 'seen-announcements';
const WELCOMED = 'welcome-seen';

export type Banner = { id: string; title?: string; text?: string; bg?: string; fg?: string; icon?: string; link?: string; linkLabel?: string; on?: boolean };
export type Announcement = { id: string; title: string; body: string; date?: string; notify?: boolean };
export type RemoteConfig = {
  welcome?: { id: string; title: string; body: string; button?: string };
  banners?: Banner[];
  announcements?: Announcement[];
  update?: { versionCode: number; versionName?: string; apkUrl: string; notes?: string; force?: boolean; enabled?: boolean };
};

export const DEFAULT_WELCOME = {
  id: 'default-1',
  title: 'أهلاً بك في بصيرة',
  body: 'رفيقك اليومي: مواقيت الصلاة والأذان، المصحف الشريف، الأذكار، القبلة، والتسبيح. كل شيء يعمل بدون إنترنت.\n\nاسمح بالإشعارات والموقع ليعمل الأذان في وقته بدقة.',
  button: 'ابدأ',
};

Notifications.setNotificationHandler({
  handleNotification: async () => ({ shouldShowBanner: true, shouldShowList: true, shouldPlaySound: true, shouldSetBadge: false }),
});

export async function cachedConfig(): Promise<RemoteConfig> {
  try { const raw = await AsyncStorage.getItem(CACHE); return raw ? JSON.parse(raw) : {}; } catch { return {}; }
}

/** One GET with a short timeout; null on any failure (offline is normal). */
async function getJson(url: string): Promise<RemoteConfig | null> {
  try {
    const ctl = new AbortController();
    const to = setTimeout(() => ctl.abort(), 8000);
    const res = await fetch(`${url}?t=${Date.now()}`, { signal: ctl.signal, headers: { 'Cache-Control': 'no-cache' } });
    clearTimeout(to);
    if (!res.ok) return null;
    return (await res.json()) as RemoteConfig;
  } catch { return null; }
}

/** One download at a time: the app and the home screen both ask on launch, and a second
 *  request would only repeat the same slow fetch. Repeat calls within a minute read the cache. */
let inflight: Promise<RemoteConfig | null> | null = null;
let lastFetch = 0;

/** Downloads the latest config when online: admin site first, raw GitHub as fallback. */
export async function refreshConfig(): Promise<RemoteConfig | null> {
  if (inflight) return inflight;
  if (Date.now() - lastFetch < 60000) return cachedConfig();
  lastFetch = Date.now();
  inflight = (async () => {
    const cfg = (await getJson(CONFIG_URL)) || (await getJson(CONFIG_FALLBACK));
    if (!cfg) return null;
    try { await AsyncStorage.setItem(CACHE, JSON.stringify(cfg)); } catch {}
    return cfg;
  })();
  try { return await inflight; } finally { inflight = null; }
}

export async function seenIds(): Promise<string[]> {
  try { return JSON.parse((await AsyncStorage.getItem(SEEN)) || '[]'); } catch { return []; }
}
export async function markSeen(ids: string[]) {
  const cur = await seenIds();
  await AsyncStorage.setItem(SEEN, JSON.stringify(Array.from(new Set([...cur, ...ids]))));
}

/** Local notification for announcements the user has not seen yet. */
let notifying = false;
export async function notifyNew(cfg: RemoteConfig) {
  if (notifying) return [];
  notifying = true;
  try {
    const done: string[] = JSON.parse((await AsyncStorage.getItem('notified-announcements')) || '[]');
    const fresh = (cfg.announcements || []).filter((a) => !done.includes(a.id));
    for (const a of fresh) {
      if (a.notify !== false) {
        try { await Notifications.scheduleNotificationAsync({ content: { title: a.title, body: a.body }, trigger: null }); } catch {}
      }
    }
    if (fresh.length) await AsyncStorage.setItem('notified-announcements', JSON.stringify([...done, ...fresh.map((a) => a.id)]));
    return fresh;
  } finally { notifying = false; }
}

export async function welcomeSeenId(): Promise<string | null> { return AsyncStorage.getItem(WELCOMED); }

// The welcome dialog is a first-launch thing and nothing else: one flag, set the moment it is
// dismissed, kept in the backup so a restore does not replay it, and unaffected by editing the
// welcome text on the dashboard (announcements are the separate path for that).
export async function welcomeEverSeen(): Promise<boolean> {
  try { return (await AsyncStorage.getItem('welcome-seen-v1')) === '1'; } catch { return false; }
}
export async function setWelcomeEverSeen(): Promise<void> {
  try { await AsyncStorage.setItem('welcome-seen-v1', '1'); } catch {}
}
export async function setWelcomeSeen(id: string) { await AsyncStorage.setItem(WELCOMED, id); }
