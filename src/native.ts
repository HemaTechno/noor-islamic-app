import { requireOptionalNativeModule } from 'expo';
import { Platform } from 'react-native';

type Native = {
  schedule(json: string): void;
  canScheduleExact(): boolean;
  importSound(src: string, title: string): string;
  openExactAlarmSettings(): void;
  hasOverlayPermission(): boolean;
  openOverlaySettings(): void;
  hasDndAccess(): boolean;
  openDndSettings(): void;
  testLock(): void;
  previewSound(name: string): boolean;
  stopPreview(): void;
  testDhikr(clip: string, title: string, body: string): boolean;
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
export const testDhikr = (clip: string, title: string, body: string): boolean => { try { return mod ? mod.testDhikr(clip, title, body) : false; } catch { return false; } };
