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
const written = new Set<string>();
const stat = { unreadable: 0, plainWrites: 0 };

const seal = async (v: string): Promise<string> => {
  const sealed = await sealLocal(v);
  if (sealed && sealed.startsWith(PREFIX)) return sealed;
  stat.plainWrites++;
  return v;
};
const open = async (k: string, v: string | null): Promise<string | null> => {
  if (v == null || !v.startsWith(PREFIX)) return v;
  const r = await openLocal(v);
  if (r.startsWith('ok:')) return r.slice(3);
  stat.unreadable++;
  return null;
};

const S = {
  async getItem(k: string) { return open(k, await RealStorage.getItem(k)); },
  async setItem(k: string, v: string) { written.add(k); return RealStorage.setItem(k, await seal(v)); },
  async removeItem(k: string) { written.add(k); return RealStorage.removeItem(k); },
  async multiGet(keys: readonly string[]) {
    const r = await RealStorage.multiGet(keys);
    const out: [string, string | null][] = [];
    for (const [k, v] of r) out.push([k, await open(k, v)]);
    return out;
  },
  async multiSet(pairs: ReadonlyArray<[string, string]>) {
    const out: [string, string][] = [];
    for (const [k, v] of pairs) { written.add(k); out.push([k, await seal(v)]); }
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
  try {
    const keys = (await RealStorage.getAllKeys()).filter((k) => k !== STATUS);
    for (const k of keys) {
      try {
        const v = await RealStorage.getItem(k);
        if (v == null) continue;
        if (v.startsWith(PREFIX)) { out.already++; continue; }
        const sealed = await sealLocal(v);
        const back = sealed ? await openLocal(sealed) : '';
        if (!sealed.startsWith(PREFIX) || back !== 'ok:' + v) { out.failed++; continue; }
        if (written.has(k)) continue; // the app wrote it meanwhile: that write is already sealed
        await RealStorage.setItem(k, sealed);
        out.migrated++;
      } catch { out.failed++; }
      // one key per turn: sealing is a Keystore round-trip, and a tight loop of them froze the app
      await new Promise((r) => setTimeout(r, 0));
    }
    await RealStorage.setItem(STATUS, JSON.stringify(out));
  } catch {}
  return out;
}

export const encryptionHealth = () => ({ ...stat });

export type EncReport = { native: boolean; sealed: number; plain: number; unreadable: number };

/** What is really on the phone right now: can the Keystore seal, and how many stored values are sealed or still plain. */
export async function encryptionReport(): Promise<EncReport> {
  const probe = await sealLocal('probe');
  const native = probe.startsWith(PREFIX) && (await openLocal(probe)) === 'ok:probe';
  let sealed = 0, plain = 0, unreadable = 0;
  try {
    const keys = (await RealStorage.getAllKeys()).filter((k) => k !== STATUS);
    const rows = await RealStorage.multiGet(keys);
    for (const [, v] of rows) { if (v == null) continue; if (v.startsWith(PREFIX)) { sealed++; if (!(await openLocal(v)).startsWith('ok:')) unreadable++; } else plain++; }
  } catch {}
  return { native, sealed, plain, unreadable };
}
