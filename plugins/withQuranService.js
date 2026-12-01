const { withAndroidManifest, AndroidConfig } = require('expo/config-plugins');

/** Adds the Quran media foreground service and the permissions it needs. */
module.exports = function withQuranService(config) {
  return withAndroidManifest(config, (cfg) => {
    const manifest = cfg.modResults;
    const app = manifest.manifest.application && manifest.manifest.application[0];
    if (app) {
      app.service = app.service || [];
      const name = 'expo.modules.baseeraprayer.QuranMediaService';
      if (!app.service.some((s) => s.$ && s.$['android:name'] === name)) {
        app.service.push({
          $: {
            'android:name': name,
            'android:exported': 'false',
            'android:foregroundServiceType': 'mediaPlayback',
          },
        });
      }
    }
    if (app) {
      const an = 'expo.modules.baseeraprayer.AdhanService';
      if (!app.service.some((s) => s.$ && s.$['android:name'] === an)) {
        app.service.push({ $: { 'android:name': an, 'android:exported': 'false', 'android:foregroundServiceType': 'mediaPlayback' } });
      }
    }
    AndroidConfig.Permissions.addPermission(manifest, 'android.permission.FOREGROUND_SERVICE');
    AndroidConfig.Permissions.addPermission(manifest, 'android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK');
    AndroidConfig.Permissions.addPermission(manifest, 'android.permission.WAKE_LOCK');
    return cfg;
  });
};
