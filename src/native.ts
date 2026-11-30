import { requireOptionalNativeModule } from 'expo';
import { Platform } from 'react-native';

type Native = {
  schedule(json: string): void;
  canScheduleExact(): boolean;
  importSound(src: string, title: string): string;
  openExactAlarmSettings(): void;
};
const mod: Native | null = Platform.OS === 'android' ? requireOptionalNativeModule<Native>('BaseeraPrayer') : null;

export const nativeSchedule = (json: string) => { try { mod?.schedule(json); } catch {} };
export const canScheduleExact = (): boolean => { try { return mod ? mod.canScheduleExact() : true; } catch { return true; } };
export const openExactAlarmSettings = () => { try { mod?.openExactAlarmSettings(); } catch {} };
export const nativeImportSound = (src: string, title: string): string | null => { try { return mod ? mod.importSound(src, title) : null; } catch { return null; } };
