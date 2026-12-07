import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Application from 'expo-application';

const ID = 'inst-id';
const SENT = 'inst-sent';
const STATS = 'stats-cache';
const PING_URL = 'https://baseera-config.vercel.app/api/ping';

export type AppStats = { installs?: number; downloads?: number };

/** A random install id (32 hex chars). Not linked to a person, a phone or an account. */
function newId(): string {
  const bytes: number[] = [];
  for (let i = 0; i < 16; i++) bytes.push(Math.floor(Math.random() * 256));
  return bytes.map((b) => b.toString(16).padStart(2, '0')).join('');
}

/**
 * Counts this install once: one anonymous random id plus the app version, sent a single time on the first launch.
 * Plain HTTPS, so no permission is asked for, and nothing personal leaves the phone. If it is offline the send simply
 * waits for a later launch.
 */
export async function pingInstallOnce(): Promise<void> {
  try {
    if (await AsyncStorage.getItem(SENT)) return;
    let id = await AsyncStorage.getItem(ID);
    if (!id) {
      id = newId();
      await AsyncStorage.setItem(ID, id);
    }
    const ctl = new AbortController();
    const to = setTimeout(() => ctl.abort(), 8000);
    const res = await fetch(PING_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ id, v: Application.nativeApplicationVersion || '' }),
      signal: ctl.signal,
    });
    clearTimeout(to);
    if (res.ok) {
      await AsyncStorage.setItem(SENT, '1');
      await fetchStats();
    }
  } catch {}
}

/** The last numbers we saw, so the info page still shows something with no internet. */
export async function cachedStats(): Promise<AppStats> {
  try {
    const raw = await AsyncStorage.getItem(STATS);
    return raw ? (JSON.parse(raw) as AppStats) : {};
  } catch {
    return {};
  }
}

/** Total downloads and installs from the counter. Falls back to the cached numbers when offline. */
export async function fetchStats(): Promise<AppStats> {
  try {
    const ctl = new AbortController();
    const to = setTimeout(() => ctl.abort(), 6000);
    const res = await fetch(PING_URL, { signal: ctl.signal });
    clearTimeout(to);
    if (!res.ok) throw new Error('http ' + res.status);
    const j = await res.json();
    const st: AppStats = { installs: Number(j.total) || 0, downloads: Number(j.downloads) || 0 };
    await AsyncStorage.setItem(STATS, JSON.stringify(st));
    return st;
  } catch {
    return cachedStats();
  }
}
