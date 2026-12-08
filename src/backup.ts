import AsyncStorage from '@react-native-async-storage/async-storage';
import * as DocumentPicker from 'expo-document-picker';
import * as Sharing from 'expo-sharing';
import * as FileSystem from 'expo-file-system/legacy';
import { AppState } from 'react-native';
import { saveBackupFile, readBackupFile, restartApp, hasStorageAccess, rememberPass, recallPass } from './native';
import { showDialog } from './components/Dialog';
import { hasSavedData } from './settings';

const ARMED = 'backup-armed-v1';
const PRE_RESTORE = 'restore-pre-v1';
const PRE_MIGRATION = 'settings-pre-migration-v1';
// wird-group-v1 is the group member token: it must never leave the phone in a backup,
// and a restored file must never be able to bring someone else's group session in.
const SKIP = (k: string) => k === 'wird-group-v1' || k === ARMED || k === PRE_RESTORE || k === PRE_MIGRATION || k.startsWith('onboard-') || k.startsWith('perms-') || k.startsWith('cache') || k.includes('-cache');

// The ward record holds the group membership token inside it, so skipping the separate
// session key is not enough: the token is stripped here, every time, and only the code and
// the name travel. After a restore the group comes back as "membership needs one tap".
function stripCredentials(data: Record<string, string>) {
  try {
    const raw = data['wird-v1'];
    if (!raw) return;
    const w = JSON.parse(raw);
    if (w && w.group) {
      w.group = { code: w.group.code || '', name: w.group.name || '', memberId: '', lastSync: 0 };
    }
    data['wird-v1'] = JSON.stringify(w);
  } catch {}
}

export async function collectBackup(): Promise<string> {
  const keys = (await AsyncStorage.getAllKeys()).filter((k) => !SKIP(k));
  const pairs = await AsyncStorage.multiGet(keys);
  const data: Record<string, string> = {};
  for (const [k, v] of pairs) if (v != null && v.length < 400000) data[k] = v;
  stripCredentials(data);
  return JSON.stringify({ app: 'baseera', v: 1, ts: Date.now(), data });
}

// Writes the same backup to a file the user owns and hands it to the share sheet,
// so it can live in Drive, WhatsApp or the phone's files instead of only inside the app.
export async function exportToFile(): Promise<boolean> {
  try {
    const json = await collectBackup();
    const uri = FileSystem.cacheDirectory + 'baseera-backup.json';
    await FileSystem.writeAsStringAsync(uri, json);
    if (!(await Sharing.isAvailableAsync())) return false;
    await Sharing.shareAsync(uri, { mimeType: 'application/json', dialogTitle: 'نسخة من بصيرة' });
    return true;
  } catch {
    return false;
  }
}

// The passkey is held in memory, and a Keystore-wrapped copy stays on this phone so saves continue after a restart. It is never written to
// storage, never logged, and never part of the backup itself.
let backupPass = '';
export const setBackupPass = (p: string) => { backupPass = p; };
// Called once the passkey has proven itself (it just sealed a backup, or it just opened one): keep it on this
// phone, wrapped by the Keystore, so the file keeps being refreshed after a restart.
let keptFor = '';
export const keepPassOnDevice = () => { if (backupPass && keptFor !== backupPass && rememberPass(backupPass)) keptFor = backupPass; };
export const hasBackupPass = () => backupPass.length > 0;

export async function saveNow(): Promise<boolean> {
  if (!backupPass) return false;
  try {
    const ok = saveBackupFile(await collectBackup(), backupPass);
    if (ok) keepPassOnDevice();
    return ok;
  } catch { return false; }
}

async function applyBackup(text: string): Promise<boolean> {
  try {
    const j = JSON.parse(text);
    if (j?.app !== 'baseera' || !j.data) return false;
    const pairs = Object.entries(j.data as Record<string, string>).filter(([k]) => !SKIP(k));
    const s = (j.data as any)['settings-v4'] ?? (j.data as any)['settings-mirror-v1'];
    if (s != null) {
      try { const p = JSON.parse(s); if (!p || typeof p !== 'object') return false; } catch { return false; }
    }
    try { await AsyncStorage.setItem(PRE_RESTORE, await collectBackup()); } catch {}
    await AsyncStorage.multiSet(pairs);
    await AsyncStorage.setItem(ARMED, '1');
    await AsyncStorage.setItem('settings-saved-at', String(Date.now()));
    return true;
  } catch { return false; }
}

export async function restoreFromPicker(): Promise<boolean> {
  try {
    const r = await DocumentPicker.getDocumentAsync({ type: '*/*', copyToCacheDirectory: true });
    if (r.canceled || !r.assets?.[0]) return false;
    const text = await FileSystem.readAsStringAsync(r.assets[0].uri);
    const ok = await applyBackup(text);
    if (ok) { showDialog({ title: 'تم الاسترجاع', body: 'هنعيد تشغيل التطبيق دلوقتي.', icon: 'check' as any, buttons: [{ text: 'تمام', style: 'primary', onPress: () => restartApp() }] }); }
    else showDialog({ title: 'الملف مش مظبوط', body: 'اختار ملف baseera-backup.json اللي اتحفظ من بصيرة.' });
    return ok;
  } catch { return false; }
}

let timer: any = null;
export function scheduleSave(delay = 4000) {
  clearTimeout(timer);
  timer = setTimeout(() => { saveNow(); }, delay);
}

let watching = false;
function startKeepFresh() {
  if (watching) return;
  watching = true;
  AppState.addEventListener('change', (st) => { if (st !== 'active') saveNow(); });
  scheduleSave(8000);
}

/**
 * First run on a new install: looks for the backup file by itself. Called when the permission screen is done
 * (file access was asked there), and again at startup. Falls back to the file picker only when nothing is found.
 */
export async function tryAutoRestore(askPicker = true): Promise<boolean> {
  try {
    const armed = !!(await AsyncStorage.getItem(ARMED));
    const saved = await hasSavedData();
    // the normal case: this install already has its own data and the file was dealt with before
    if (armed && saved) { startKeepFresh(); return false; }
    const txt = readBackupFile(backupPass);
    if (txt === '!need') {
      // the file is sealed and this session has no passkey: leave it untouched, ask nothing
      // until the person opens the backup screen and types it.
      startKeepFresh();
      return false;
    }
    if (txt === '!bad') {
      // the file could not be authenticated: edited by hand, truncated, or another format.
      // Say so once and start clean instead of importing something that is not his data.
      await AsyncStorage.setItem(ARMED, '1').catch(() => {});
      showDialog({
        title: 'الباسكي غلط',
        body: 'الباسكي مش بيفتح الملف ده (أو الملف اتعدّل). مفيش حاجة اتغيّرت على جهازك، والملف سايبينه في مكانه.',
        buttons: [{ text: 'تمام', style: 'primary' }],
      });
      startKeepFresh();
      return false;
    }
    if (txt && (await applyBackup(txt))) {
      keepPassOnDevice();
      // Restore is silent on purpose: the person deleted the app and expects their data back,
      // not a question. The state is applied and the screens read it on the next render.
      startKeepFresh();
      return true;
    }
    if (!txt) {
      // nothing readable: no permission yet, or the file is not written. Never give up for good.
      if (saved) { await AsyncStorage.setItem(ARMED, '1'); }
      startKeepFresh();
      return false;
    }
    // Nothing found: stay quiet and keep looking on the next launch. The manual picker
    // stays available from settings, but a fresh install is never asked a question.
    startKeepFresh();
  } catch {}
  return false;
}

/** Startup: existing installs just keep the file fresh. A brand-new install waits for the permission screen, then restores. */
export async function initBackup() {
  try {
    if (!backupPass) { const kept = recallPass(); if (kept) backupPass = kept; }
    const armed = await AsyncStorage.getItem(ARMED);
    const saved = await hasSavedData();
    if (saved) { if (!armed) await AsyncStorage.setItem(ARMED, '1'); startKeepFresh(); return; }
    // no saved data at all: either a brand-new install or one that lost its data. Look for the file every launch
    // until we actually read it, instead of arming ourselves out of trying.
    await tryAutoRestore(true);
  } catch {}
}
