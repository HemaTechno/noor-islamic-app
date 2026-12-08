import { useEffect, useState } from 'react';
import AsyncStorage from '@react-native-async-storage/async-storage';

/**
 * «مرشد بصيرة» — the guide tab.
 *
 * The tab carries a dot until the person finishes or skips the guide once. The flag is local and
 * small, and it lives in the backup like the other settings.
 */
const KEY = 'guide-seen-v1';

let seen = false;
let loaded = false;
const subs = new Set<() => void>();
const ping = () => { subs.forEach((f) => { try { f(); } catch {} }); };

export async function loadGuideSeen(): Promise<void> {
  try { seen = (await AsyncStorage.getItem(KEY)) === '1'; } catch {}
  loaded = true;
  ping();
}

export async function setGuideSeen(): Promise<void> {
  seen = true;
  loaded = true;
  ping();
  try { await AsyncStorage.setItem(KEY, '1'); } catch {}
}

/** `null` while the flag is still being read, so the dot never flashes on a seen guide. */
export function useGuideSeen(): boolean | null {
  const [, bump] = useState(0);
  useEffect(() => {
    const f = () => bump((x) => x + 1);
    subs.add(f);
    if (!loaded) loadGuideSeen();
    return () => { subs.delete(f); };
  }, []);
  return loaded ? seen : null;
}
