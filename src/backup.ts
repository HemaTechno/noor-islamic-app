import AsyncStorage from '@react-native-async-storage/async-storage';
import * as DocumentPicker from 'expo-document-picker';
import * as FileSystem from 'expo-file-system/legacy';
import { AppState } from 'react-native';
import { saveBackupFile, readBackupFile, restartApp } from './native';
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

/** Runs once at startup: restores automatically after a reinstall when the saved file is reachable, else offers the picker. Then keeps the file fresh. */
export async function initBackup() {
  try {
    const armed = await AsyncStorage.getItem(ARMED);
    if (!armed) {
      const fresh = (await AsyncStorage.getItem('settings-v4')) == null;
      if (!fresh) {
        await AsyncStorage.setItem(ARMED, '1');
      } else {
        const txt = readBackupFile();
        if (txt && (await applyBackup(txt))) {
          showDialog({ title: 'رجّعنا إعداداتك', body: 'لقينا النسخة الاحتياطية ورجّعنا كل حاجة (الإعدادات، الإقامة، الاستريك، التسبيح).', buttons: [{ text: 'تمام', style: 'primary', onPress: () => restartApp() }] });
          return;
        }
        await AsyncStorage.setItem(ARMED, '1');
        showDialog({
          title: 'عندك نسخة قديمة؟',
          body: 'لو كنت مستخدم بصيرة قبل كده وعندك ملف baseera-backup.json في مجلد Documents/Baseera، اختاره ونرجّع كل حاجة.',
          buttons: [
            { text: 'اختار الملف', style: 'primary', onPress: () => { restoreFromPicker(); } },
            { text: 'لا، ابدأ جديد', style: 'ghost' },
          ],
        });
        return;
      }
    }
    AppState.addEventListener('change', (st) => { if (st !== 'active') saveNow(); });
    scheduleSave(8000);
  } catch {}
}
