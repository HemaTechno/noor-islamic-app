import { requireOptionalNativeModule } from 'expo';
import { Platform } from 'react-native';

type Native = {
  schedule(json: string): void;
  canScheduleExact(): boolean;
  openExactAlarmSettings(): void;
};
const mod: Native | null = Platform.OS === 'android' ? requireOptionalNativeModule<Native>('BaseeraPrayer') : null;

export const nativeSchedule = (json: string) => { try { mod?.schedule(json); } catch {} };
export const canScheduleExact = (): boolean => { try { return mod ? mod.canScheduleExact() : true; } catch { return true; } };
export const openExactAlarmSettings = () => { try { mod?.openExactAlarmSettings(); } catch {} };
