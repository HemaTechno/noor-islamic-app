import * as FileSystem from 'expo-file-system/legacy';
import * as IntentLauncher from 'expo-intent-launcher';
import * as Application from 'expo-application';
import { Platform } from 'react-native';

export function installedVersionCode(): number {
  const v = Application.nativeBuildVersion;
  return v ? parseInt(v, 10) || 0 : 0;
}

/** Downloads the APK with progress, then opens Android's package installer. */
export async function downloadAndInstall(url: string, onProgress: (p: number) => void): Promise<void> {
  if (Platform.OS !== 'android') throw new Error('android only');
  const dest = (FileSystem.cacheDirectory || '') + 'baseera-update.apk';
  try { await FileSystem.deleteAsync(dest, { idempotent: true }); } catch {}
  const dl = FileSystem.createDownloadResumable(url, dest, {}, (p) => {
    if (p.totalBytesExpectedToWrite > 0) onProgress(p.totalBytesWritten / p.totalBytesExpectedToWrite);
  });
  const r = await dl.downloadAsync();
  if (!r || r.status !== 200) throw new Error('download failed');
  const uri = await FileSystem.getContentUriAsync(r.uri);
  await IntentLauncher.startActivityAsync('android.intent.action.INSTALL_PACKAGE', {
    data: uri,
    flags: 1 | 268435456, // READ_URI_PERMISSION | NEW_TASK
    type: 'application/vnd.android.package-archive',
  });
}
