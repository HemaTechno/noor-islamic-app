import AsyncStorage from '@react-native-async-storage/async-storage';
import * as DocumentPicker from 'expo-document-picker';
import * as FileSystem from 'expo-file-system/legacy';
import { AppState } from 'react-native';
import { saveBackupFile, readBackupFile, restartApp, hasStorageAccess } from './native';
import { showDialog } from './components/Dialog';

const ARMED = 'backup-armed-v1';
const SKIP = (k: string) => k === ARMED || k.startsWith('onboard-') || k.startsWith('perms-') || k.startsWith('cache') || k.includes('-cache');

export async function collectBackup(): Promise<string> {
  const keys = (await AsyncStorage.getAllKeys()).filter((k) => !SKIP(k));
  const pairs = await AsyncStorage.multiGet(keys);
  const data: Record<string, string> = {};
  for (const [k, v] of pairs) if (v != null && v.length < 400000) data[k] = v;
  return JSON.stringify({ app: 'baseera', v: 1, ts: Date.now(), data });
}

export async function saveNow(): Promise<boolean> {
  try { return saveBackupFile(await collectBackup()); } catch { return false; }
}

async function applyBackup(text: string): Promise<boolean> {
  try {
    const j = JSON.parse(text);
    if (j?.app !== 'baseera' || !j.data) return false;
    const pairs = Object.entries(j.data as Record<string, string>).filter(([k]) => !SKIP(k));
    await AsyncStorage.multiSet(pairs);
    await AsyncStorage.setItem(ARMED, '1');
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
    if (await AsyncStorage.getItem(ARMED)) { startKeepFresh(); return false; }
    const txt = readBackupFile();
    if (txt && (await applyBackup(txt))) {
      showDialog({ title: 'رجّعنا إعداداتك', body: 'لقينا النسخة الاحتياطية ورجّعنا كل حاجة (الإعدادات، الإقامة، الاستريك، التسبيح).', buttons: [{ text: 'تمام', style: 'primary', onPress: () => restartApp() }] });
      return true;
    }
    if (!askPicker) return false;
    await AsyncStorage.setItem(ARMED, '1');
    startKeepFresh();
    showDialog({
      title: 'مالقيناش نسخة احتياطية',
      body: hasStorageAccess()
        ? 'مفيش ملف baseera-backup.json في Documents/Baseera. لو عندك ملف في مكان تاني اختاره بإيدك.'
        : 'عشان نلاقي نسختك لوحدنا لازم تسمح لبصيرة بالوصول للملفات (من الإعدادات > النسخ الاحتياطي). أو اختار الملف بإيدك.',
      buttons: [
        { text: 'اختار الملف', style: 'primary', onPress: () => { restoreFromPicker(); } },
        { text: 'ابدأ جديد', style: 'ghost' },
      ],
    });
  } catch {}
  return false;
}

/** Startup: existing installs just keep the file fresh. A brand-new install waits for the permission screen, then restores. */
export async function initBackup() {
  try {
    const armed = await AsyncStorage.getItem(ARMED);
    if (armed) { startKeepFresh(); return; }
    const fresh = (await AsyncStorage.getItem('settings-v4')) == null;
    if (!fresh) { await AsyncStorage.setItem(ARMED, '1'); startKeepFresh(); return; }
    // fresh install: if file access is already granted, restore now; otherwise the permission screen calls tryAutoRestore when it closes
    if (hasStorageAccess()) { await tryAutoRestore(false); }
  } catch {}
}
