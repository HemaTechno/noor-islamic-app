import { useEffect, useState } from 'react';
import { getSettingsSync, loadSettings, onSettings, Settings, updateSettings } from './settings';
import { reschedule } from './notifications';

let timer: any = null;
/** Save a settings change, re-arm alarms/widgets shortly after (debounced). */
export async function commit(fn: (s: Settings) => void) {
  const next = await updateSettings(fn);
  clearTimeout(timer);
  timer = setTimeout(() => { reschedule(); }, 500);
}

export function useSettings(): [Settings, (fn: (s: Settings) => void) => void] {
  const [st, setSt] = useState<Settings>(getSettingsSync());
  useEffect(() => { loadSettings().then(setSt); return onSettings(setSt); }, []);
  return [st, commit];
}
