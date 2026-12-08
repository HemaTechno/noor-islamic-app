import RealStorage from '@react-native-async-storage/async-storage';
import { sealLocal, openLocal } from './native';

/**
 * Local data at rest. Metro points every import of AsyncStorage here (see metro.config.js), so the
 * ward, the streak, the settings and everything else in local storage is stored as AES-256-GCM
 * ciphertext under a Keystore key that cannot be exported from the phone.
 *
 * Reads accept both forms, so an existing install keeps working the moment it updates: plain values
 * are returned as they are and sealed on the next write or by migrateLocalData().
 * If the native side cannot seal a value, the value is written as it is (the app keeps working and
 * the ward is not lost) and counted as "plain" in the status.
 */
const PREFIX = 'bsr1:';
const STATUS = 'enc-status-v1';
const LOG = 'boot-log-v1';
const written = new Set<string>();
const stat = { unreadable: 0, plainWrites: 0, slow: 0 };

/** The real AsyncStorage, unsealed. Only for the startup log: it has to work when the Keystore does not. */
export const rawStorage = RealStorage;

/**
 * No native Keystore call is allowed to hold the app up.
 *
 * On some phones (a Huawei Nova 12s is the one that showed it) the Keystore call does not fail, it
 * simply never answers. A promise that never settles used to be enough to leave the app on its
 * splash forever, because the first settings read awaited it. Every call here now has a deadline:
 * past it the value is treated as unavailable, encryption is switched off for the rest of the run,
 * and the app keeps working with plain storage instead of hanging.
 */
const DEADLINE = 2500;
/** The first call may have to generate the key, which is slower on a cold start. */
const FIRST = 12000;
let nativeDead = false;
let firstDone = false;
let logLines: string[] = [];

/** True when a Keystore call timed out: encryption is off for this run. */
export const storageDegraded = () => nativeDead;

/** Startup log, written through plain AsyncStorage so a hung Keystore cannot silence it. */
export function bootLog(what: string) {
  const line = new Date().toISOString().slice(11, 23) + ' ' + what;
  logLines = logLines.concat(line).slice(-60);
  // Never throw from here. This runs on a cold start, and an exception thrown while the modules are
  // still evaluating leaves the entry component unregistered, so the app never leaves its splash.
  // AsyncStorage may not be usable yet at that moment, so the write is skipped rather than trusted.
  try {
    const s: any = RealStorage;
    if (s && typeof s.setItem === 'function') {
      const p = s.setItem(LOG, logLines.join('\n'));
      if (p && typeof p.catch === 'function') p.catch(() => {});
    }
  } catch {}
}
export async function readBootLog(): Promise<string> {
  try { const v = await RealStorage.getItem(LOG); if (v) logLines = v.split('\n'); } catch {}
  return logLines.join('\n');
}

const TIMEOUT = '__timeout__';
const within = <T,>(p: Promise<T>, ms: number, fallback: T): Promise<T> =>
  Promise.race([p.catch(() => fallback), new Promise<T>((res) => { setTimeout(() => res(fallback), ms); })]);
const limit = () => (firstDone ? DEADLINE : FIRST);

const sealNative = async (v: string): Promise<string> => {
  if (nativeDead) return '';
  const t0 = Date.now();
  const r = await within(sealLocal(v), limit(), TIMEOUT);
  firstDone = true;
  if (r === TIMEOUT) {
    nativeDead = true;
    stat.slow++;
    bootLog('seal timed out after ' + (Date.now() - t0) + 'ms: encryption off for this run');
    return '';
  }
  return r;
};
const openNative = async (blob: string): Promise<string> => {
  if (nativeDead) return '';
  const t0 = Date.now();
  const r = await within(openLocal(blob), limit(), TIMEOUT);
  firstDone = true;
  if (r === TIMEOUT) {
    nativeDead = true;
    stat.slow++;
    bootLog('open timed out after ' + (Date.now() - t0) + 'ms: encryption off for this run');
    return '';
  }
  return r;
};

const seal = async (v: string): Promise<string> => {
  const sealed = await sealNative(v);
  if (sealed && sealed.startsWith(PREFIX)) return sealed;
  stat.plainWrites++;
  return v;
};
const open = async (k: string, v: string | null): Promise<string | null> => {
  if (v == null || !v.startsWith(PREFIX)) return v;
  const r = await openNative(v);
  if (r.startsWith('ok:')) return r.slice(3);
  stat.unreadable++;
  unreadableKeys.add(k);
  bootLog('unreadable value: ' + k);
  return null;
};
/**
 * A value we could not open must never be overwritten with what the app fell back to. Losing the
 * ward, the streak and the settings to a Keystore that did not answer for a moment is worse than a
 * session where changes are not saved; the log says which keys were held back.
 */
const unreadableKeys = new Set<string>();
const held = (k: string) => {
  if (!unreadableKeys.has(k)) return false;
  bootLog('write held back to keep an unreadable value: ' + k);
  return true;
};


const S = {
  async getItem(k: string) {
    const v = await RealStorage.getItem(k);
    if (v && v.startsWith(PREFIX) && !firstDone) bootLog('first read is sealed: ' + k);
    return open(k, v);
  },
  async setItem(k: string, v: string) { if (held(k)) return; written.add(k); return RealStorage.setItem(k, await seal(v)); },
  async removeItem(k: string) { written.add(k); return RealStorage.removeItem(k); },
  async multiGet(keys: readonly string[]) {
    const r = await RealStorage.multiGet(keys);
    const out: [string, string | null][] = [];
    for (const [k, v] of r) out.push([k, await open(k, v)]);
    return out;
  },
  async multiSet(pairs: ReadonlyArray<[string, string]>) {
    const out: [string, string][] = [];
    for (const [k, v] of pairs) { if (held(k)) continue; written.add(k); out.push([k, await seal(v)]); }
    return RealStorage.multiSet(out);
  },
  async multiRemove(keys: readonly string[]) { keys.forEach((k) => written.add(k)); return RealStorage.multiRemove(keys); },
  getAllKeys: () => RealStorage.getAllKeys(),
  clear: () => RealStorage.clear(),
  mergeItem: (k: string, v: string) => RealStorage.mergeItem(k, v),
  multiMerge: (p: ReadonlyArray<[string, string]>) => RealStorage.multiMerge(p.map(([k, v]) => [k, v] as [string, string])),
  flushGetRequests: () => RealStorage.flushGetRequests(),
};
export default S;

export type EncStatus = { migrated: number; failed: number; already: number; at: number };

/**
 * One pass over what is already on the phone: every plain value is sealed in place. A value is
 * written back only after the sealed copy has been opened again and matches the original byte for
 * byte, and only if the app has not written that key in the meantime. A value that fails any check
 * is left exactly as it was (still readable, still plain) and counted in `failed`.
 */
export async function migrateLocalData(): Promise<EncStatus> {
  const out: EncStatus = { migrated: 0, failed: 0, already: 0, at: Date.now() };
  if (nativeDead) { bootLog('migration skipped: encryption is off for this run'); return out; }
  try {
    const keys = (await RealStorage.getAllKeys()).filter((k) => k !== STATUS && k !== LOG);
    for (const k of keys) {
      try {
        const v = await RealStorage.getItem(k);
        if (v == null) continue;
        if (v.startsWith(PREFIX)) { out.already++; continue; }
        const sealed = await sealNative(v);
        if (nativeDead) { out.failed++; break; } // the Keystore stopped answering: stop, never spin
        const back = sealed ? await openNative(sealed) : '';
        if (nativeDead) { out.failed++; break; }
        if (!sealed.startsWith(PREFIX) || back !== 'ok:' + v) { out.failed++; continue; }
        if (written.has(k)) continue; // the app wrote it meanwhile: that write is already sealed
        await RealStorage.setItem(k, sealed);
        out.migrated++;
      } catch { out.failed++; }
      // one key per turn: sealing is a Keystore round-trip, and a tight loop of them froze the app
      await new Promise((r) => setTimeout(r, 0));
    }
    await RealStorage.setItem(STATUS, JSON.stringify(out));
    bootLog('migration: ' + out.migrated + ' sealed, ' + out.failed + ' failed, ' + out.already + ' already');
  } catch {}
  return out;
}

export const encryptionHealth = () => ({ ...stat });

export type EncReport = { native: boolean; sealed: number; plain: number; unreadable: number; degraded: boolean };

/** What is really on the phone right now: can the Keystore seal, and how many stored values are sealed or still plain. */
export async function encryptionReport(): Promise<EncReport> {
  const probe = await sealNative('probe');
  const native = probe.startsWith(PREFIX) && (await openNative(probe)) === 'ok:probe';
  let sealed = 0, plain = 0, unreadable = 0;
  try {
    const keys = (await RealStorage.getAllKeys()).filter((k) => k !== STATUS && k !== LOG);
    const rows = await RealStorage.multiGet(keys);
    for (const [, v] of rows) {
      if (v == null) continue;
      if (v.startsWith(PREFIX)) { sealed++; const r = await openNative(v); if (!r.startsWith('ok:')) unreadable++; }
      else plain++;
    }
  } catch {}
  return { native, sealed, plain, unreadable, degraded: nativeDead };
}
