import { requireOptionalNativeModule } from 'expo';
import { Platform } from 'react-native';

type Native = {
  schedule(json: string): void;
  canScheduleExact(): boolean;
  importSound(src: string, title: string): string;
  openExactAlarmSettings(): void;
  isIgnoringBattery(): boolean;
  openBatterySettings(): void;
  openAutostartSettings(): boolean;
  hasOverlayPermission(): boolean;
  openOverlaySettings(): void;
  hasDndAccess(): boolean;
  openDndSettings(): void;
  testLock(): void;
  previewSound(name: string): boolean;
  stopPreview(): void;
  testDhikr(clip: string, title: string, body: string): boolean;
  quranPlay(payload: string, index: number): boolean;
  quranCommand(action: string): boolean;
  quranSeek(seconds: number): boolean;
  quranState(): string;
  downloadNotify(text: string, done: number, total: number): boolean;
  downloadClear(): boolean;
  downloadCancelled(): boolean;
  downloadResetCancel(): boolean;
  saveBackup(json: string): boolean;
  readBackup(): string;
  restartApp(): void;
  takePendingDone(): string;
};
const mod: Native | null = Platform.OS === 'android' ? requireOptionalNativeModule<Native>('BaseeraPrayer') : null;

export const nativeSchedule = (json: string) => { try { mod?.schedule(json); } catch {} };
export const canScheduleExact = (): boolean => { try { return mod ? mod.canScheduleExact() : true; } catch { return true; } };
export const openExactAlarmSettings = () => { try { mod?.openExactAlarmSettings(); } catch {} };
export const nativeImportSound = (src: string, title: string): string | null => { try { return mod ? mod.importSound(src, title) : null; } catch { return null; } };
export const hasOverlayPermission = (): boolean => { try { return mod ? mod.hasOverlayPermission() : false; } catch { return false; } };
export const openOverlaySettings = () => { try { mod?.openOverlaySettings(); } catch {} };
export const hasDndAccess = (): boolean => { try { return mod ? mod.hasDndAccess() : false; } catch { return false; } };
export const openDndSettings = () => { try { mod?.openDndSettings(); } catch {} };
export const testLock = () => { try { mod?.testLock(); } catch {} };
export const previewSound = (name: string): boolean => { try { return mod ? mod.previewSound(name) : false; } catch { return false; } };
export const stopPreview = () => { try { mod?.stopPreview(); } catch {} };
export const QURAN_TOGGLE = 'expo.modules.baseeraprayer.QURAN_TOGGLE';
export const QURAN_NEXT = 'expo.modules.baseeraprayer.QURAN_NEXT';
export const QURAN_PREV = 'expo.modules.baseeraprayer.QURAN_PREV';
export const QURAN_STOP = 'expo.modules.baseeraprayer.QURAN_STOP';
export type QuranState = { playing: boolean; index: number; position: number; duration: number; ready: boolean; count: number };
export const quranPlay = (payload: string, index: number): boolean => { try { return mod ? mod.quranPlay(payload, index) : false; } catch { return false; } };
export const quranCommand = (action: string): boolean => { try { return mod ? mod.quranCommand(action) : false; } catch { return false; } };
export const quranSeek = (seconds: number): boolean => { try { return mod ? mod.quranSeek(seconds) : false; } catch { return false; } };
export const quranState = (): QuranState | null => { try { const r = mod ? mod.quranState() : ''; return r ? JSON.parse(r) : null; } catch { return null; } };
export const testDhikr = (clip: string, title: string, body: string): boolean => { try { return mod ? mod.testDhikr(clip, title, body) : false; } catch { return false; } };

export const isIgnoringBattery = (): boolean => { try { return mod ? mod.isIgnoringBattery() : true; } catch { return true; } };
export const openBatterySettings = () => { try { mod?.openBatterySettings(); } catch {} };
export const openAutostartSettings = (): boolean => { try { return !!mod?.openAutostartSettings(); } catch { return false; } };

export const downloadNotify = (text: string, done: number, total: number) => { try { mod?.downloadNotify(text, done, total); } catch {} };
export const downloadClear = () => { try { mod?.downloadClear(); } catch {} };
export const downloadCancelled = (): boolean => { try { return mod ? mod.downloadCancelled() : false; } catch { return false; } };
export const downloadResetCancel = () => { try { mod?.downloadResetCancel(); } catch {} };

export const saveBackupFile = (json: string): boolean => { try { return !!mod?.saveBackup(json); } catch { return false; } };
export const readBackupFile = (): string => { try { return mod?.readBackup() || ''; } catch { return ''; } };
export const restartApp = () => { try { mod?.restartApp(); } catch {} };
export const takePendingDone = (): string[] => { try { const r = mod ? mod.takePendingDone() : '[]'; const a = JSON.parse(r || '[]'); return Array.isArray(a) ? a : []; } catch { return []; } };
