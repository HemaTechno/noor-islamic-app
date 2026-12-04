import * as Application from 'expo-application';

/**
 * The version code of the APK that is actually installed on the phone.
 *
 * There is deliberately no installer here any more. بصيرة never downloads or installs an APK by itself: the update
 * notice only opens the download link in the browser, so the app asks for no install permission and stays clean in
 * front of Play Protect.
 */
export function installedVersionCode(): number {
  const v = Application.nativeBuildVersion;
  return v ? parseInt(v, 10) || 0 : 0;
}
