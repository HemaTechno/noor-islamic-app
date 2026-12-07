import * as Updates from 'expo-updates';

// Over-the-air JavaScript updates while the app is still being built. The app fetches the newest bundle from the update
// manifest and switches to it straight away, with no download button and no prompt. Native changes (Kotlin, permissions,
// manifest, bundled sounds/fonts) still need a new APK; only the JS/TS part can arrive this way.
// The manifest URL lives in app.json under expo.updates. Set expo.updates.enabled to false (or empty the url) to switch it off.

let asked = false;

export async function otaCheck(): Promise<void> {
  if (asked) return;
  asked = true;
  try {
    if (!Updates.isEnabled) return;
    const r = await Updates.checkForUpdateAsync();
    if (!r.isAvailable) return;
    await Updates.fetchUpdateAsync();
    await Updates.reloadAsync();
  } catch {}
}
