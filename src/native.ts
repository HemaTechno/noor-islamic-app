import { requireOptionalNativeModule } from 'expo';
import { Platform } from 'react-native';

type Native = {
  schedule(json: string): void;
  canScheduleExact(): boolean;
  refreshWidgets(): void;
  widgetLog(): string;
  clearWidgetLog(): void;
  importSound(src: string, title: string): string;
  openExactAlarmSettings(): void;
  isIgnoringBattery(): boolean;
  openBatterySettings(): void;
  openAutostartSettings(): boolean;
  hasOverlayPermission(): boolean;
  openOverlaySettings(): void;
  hasDndAccess(): boolean;
  openDndSettings(): void;
  alarmVolume(): number;
  openSoundSettings(): void;
  testLock(): void;
  cancelLock(prayer: string): void;
  previewSound(name: string): boolean;
  stopPreview(): void;
  testDhikr(clip: string, title: string, body: string): boolean;
  quranPlay(payload: string, index: number): boolean;
  quranCommand(action: string): boolean;
  quranSeek(seconds: number): boolean;
  quranState(): string;
  quranPicked(): string;
  quranSetReciter(id: string): boolean;
  pinWidget(name: string): boolean;
  takeRoute(): string;
  downloadNotify(text: string, done: number, total: number): boolean;
  downloadClear(): boolean;
  downloadCancelled(): boolean;
  downloadResetCancel(): boolean;
  setAppIcon(variant: string): boolean;
  getAppIcon(): string;
  saveBackup(json: string, pass: string): boolean;
  readBackup(pass: string): string;
  rememberPass(pass: string): boolean;
  recallPass(): string;
  forgetPass(): boolean;
  sealLocal(plain: string): Promise<string>;
  openLocal(blob: string): Promise<string>;
  hasStorageAccess(): boolean;
  openNotificationSettings(): void;
  openAppDetails(): void;
  openStorageSettings(): void;
  restartApp(): void;
  takePendingDone(): string;
  tarteelInit(dir: string): Promise<string>;
  tarteelStart(): string;
  tarteelPoll(): string;
  tarteelStop(): Promise<string>;
  tarteelCancel(): void;
};
const mod: Native | null = Platform.OS === 'android' ? requireOptionalNativeModule<Native>('BaseeraPrayer') : null;

export const nativeSchedule = (json: string) => { try { mod?.schedule(json); } catch {} };
export const refreshWidgets = () => { try { mod?.refreshWidgets(); } catch {} };
export type WidgetLogData = { fails: { t: number; tag: string; w: number; h: number; err: string }[]; oks: Record<string, { t: number; w: number; h: number }> };
/** Every widget draw that threw, newest first, plus the last time each widget drew fine. */
export const widgetLog = (): WidgetLogData => { try { const r = mod ? mod.widgetLog() : ''; const o = JSON.parse(r || '{}'); return { fails: Array.isArray(o && o.fails) ? o.fails : [], oks: o && typeof o.oks === 'object' && o.oks ? o.oks : {} }; } catch { return { fails: [], oks: {} }; } };
export const clearWidgetLog = () => { try { mod?.clearWidgetLog(); } catch {} };
export const canScheduleExact = (): boolean => { try { return mod ? mod.canScheduleExact() : true; } catch { return true; } };
export const openExactAlarmSettings = () => { try { mod?.openExactAlarmSettings(); } catch {} };
export const nativeImportSound = (src: string, title: string): string | null => { try { return mod ? mod.importSound(src, title) : null; } catch { return null; } };
export const hasOverlayPermission = (): boolean => { try { return mod ? mod.hasOverlayPermission() : false; } catch { return false; } };
export const openOverlaySettings = () => { try { mod?.openOverlaySettings(); } catch {} };
export const hasDndAccess = (): boolean => { try { return mod ? mod.hasDndAccess() : false; } catch { return false; } };
export const openDndSettings = () => { try { mod?.openDndSettings(); } catch {} };
/** Alarm stream level 0..1, or -1 when it cannot be read. The adhan plays on this stream. */
export const alarmVolume = (): number => { try { return mod ? mod.alarmVolume() : -1; } catch { return -1; } };
export const openSoundSettings = () => { try { mod?.openSoundSettings(); } catch {} };
export const cancelLock = (k: string) => { try { mod?.cancelLock(k); } catch {} };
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
export type QuranPicked = { reciter: string; surah: number };
/** The reciter and surah last chosen from the lock-screen / notification picker. */
export const quranPicked = (): QuranPicked | null => { try { const r = mod ? mod.quranPicked() : ''; return r ? JSON.parse(r) : null; } catch { return null; } };
/** Keeps the native picker in step with the reciter chosen inside the app. */
export const quranSetReciter = (id: string): boolean => { try { return mod ? mod.quranSetReciter(id) : false; } catch { return false; } };
/** Asks the launcher to put one of our widgets on the home screen (Android 8+). */
export const pinWidget = (name: string): boolean => { try { return mod ? mod.pinWidget(name) : false; } catch { return false; } };
/** The screen a tapped notification asked for, read once and cleared. */
export const takeRoute = (): string => { try { return mod ? mod.takeRoute() : ''; } catch { return ''; } };
export const testDhikr = (clip: string, title: string, body: string): boolean => { try { return mod ? mod.testDhikr(clip, title, body) : false; } catch { return false; } };

export const isIgnoringBattery = (): boolean => { try { return mod ? mod.isIgnoringBattery() : true; } catch { return true; } };
export const openBatterySettings = () => { try { mod?.openBatterySettings(); } catch {} };
export const openAutostartSettings = (): boolean => { try { return !!mod?.openAutostartSettings(); } catch { return false; } };

export const downloadNotify = (text: string, done: number, total: number) => { try { mod?.downloadNotify(text, done, total); } catch {} };
export const downloadClear = () => { try { mod?.downloadClear(); } catch {} };
export const downloadCancelled = (): boolean => { try { return mod ? mod.downloadCancelled() : false; } catch { return false; } };
export const downloadResetCancel = () => { try { mod?.downloadResetCancel(); } catch {} };

export const setAppIcon = (variant: string): boolean => { try { return !!mod?.setAppIcon(variant); } catch { return false; } };
export const getAppIcon = (): string => { try { return mod?.getAppIcon() || 'IconDefault'; } catch { return 'IconDefault'; } };
export const saveBackupFile = (json: string, pass: string): boolean => { try { return mod ? mod.saveBackup(json, pass) : false; } catch { return false; } };
export const readBackupFile = (pass: string): string => { try { return mod ? mod.readBackup(pass) : ''; } catch { return ''; } };
export const rememberPass = (p: string): boolean => { try { return !!mod?.rememberPass(p); } catch { return false; } };
export const recallPass = (): string => { try { return mod?.recallPass() || ''; } catch { return ''; } };
export const forgetPass = () => { try { mod?.forgetPass(); } catch {} };
/** '' = the native side could not seal (or the module is missing) */
export const sealLocal = async (plain: string): Promise<string> => { try { return mod ? (await mod.sealLocal(plain)) || '' : ''; } catch { return ''; } };
/** 'ok:' + text on success, '' when the blob cannot be opened */
export const openLocal = async (blob: string): Promise<string> => { try { return mod ? (await mod.openLocal(blob)) || '' : ''; } catch { return ''; } };
export const hasStorageAccess = (): boolean => { try { return !!mod?.hasStorageAccess(); } catch { return false; } };
export const openStorageSettings = () => { try { mod?.openStorageSettings(); } catch {} };
export const openNotificationSettings = () => { try { mod?.openNotificationSettings(); } catch {} };
export const openAppDetails = () => { try { mod?.openAppDetails(); } catch {} };
export const restartApp = () => { try { mod?.restartApp(); } catch {} };
export const takePendingDone = (): string[] => { try { const r = mod ? mod.takePendingDone() : '[]'; const a = JSON.parse(r || '[]'); return Array.isArray(a) ? a : []; } catch { return []; } };

// Offline recitation recognizer (sherpa-onnx). Errors come back as text, '' = ok.
export const tarteelInit = async (dir: string): Promise<string> => { try { return mod ? await mod.tarteelInit(dir) : 'not android'; } catch (e: any) { return String(e?.message || e); } };
export const tarteelStart = (): string => { try { return mod ? mod.tarteelStart() : 'not android'; } catch (e: any) { return String(e?.message || e); } };
export const tarteelPoll = (): { text: string; fixed?: string; level: number; rec: boolean; err: string } | null => { try { const r = mod ? mod.tarteelPoll() : ''; return r ? JSON.parse(r) : null; } catch { return null; } };
export const tarteelStop = async (): Promise<string> => { try { return mod ? await mod.tarteelStop() : ''; } catch { return ''; } };
export const tarteelCancel = () => { try { mod?.tarteelCancel(); } catch {} };
