import AsyncStorage from '@react-native-async-storage/async-storage';
import { AppState } from 'react-native';
import { takePendingDone } from './native';

type Cb = () => void;
const subs = new Set<Cb>();
export const onDoneSynced = (cb: Cb) => { subs.add(cb); return () => { subs.delete(cb); }; };

/** Prayers confirmed from the lock screen are kept natively; merge them into the prayer log (same store as the in-app button). */
export async function syncPendingDone() {
  const keys = takePendingDone();
  if (!keys.length) return;
  let map: Record<string, boolean> = {};
  try { const raw = await AsyncStorage.getItem('prayer-done'); map = raw ? JSON.parse(raw) : {}; } catch {}
  keys.forEach((k) => { map[k] = true; });
  await AsyncStorage.setItem('prayer-done', JSON.stringify(map));
  subs.forEach((cb) => { try { cb(); } catch {} });
}

export function initDoneSync() {
  syncPendingDone();
  AppState.addEventListener('change', (st) => { if (st === 'active') syncPendingDone(); });
}
