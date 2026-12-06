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
    if (app) {
      app.activity = app.activity || [];
      const act = 'expo.modules.baseeraprayer.AdhanActivity';
      if (!app.activity.some((a) => a.$ && a.$['android:name'] === act)) {
        app.activity.push({ $: {
          'android:name': act, 'android:exported': 'false', 'android:launchMode': 'singleTask',
          'android:showWhenLocked': 'true', 'android:turnScreenOn': 'true', 'android:excludeFromRecents': 'true',
          'android:taskAffinity': '', 'android:theme': '@android:style/Theme.Material.NoActionBar',
        } });
      }
    }
    if (app) {
      const pact = 'expo.modules.baseeraprayer.QuranPickerActivity';
      if (!app.activity.some((a) => a.$ && a.$['android:name'] === pact)) {
        app.activity.push({ $: {
          'android:name': pact, 'android:exported': 'false', 'android:launchMode': 'singleTask',
          'android:excludeFromRecents': 'true', 'android:taskAffinity': '',
          'android:theme': '@android:style/Theme.Material.NoActionBar',
        } });
      }
    }
    if (app) {
      const lact = 'expo.modules.baseeraprayer.LockActivity';
      if (!app.activity.some((a) => a.$ && a.$['android:name'] === lact)) {
        app.activity.push({ $: {
          'android:name': lact, 'android:exported': 'false', 'android:launchMode': 'singleTask',
          'android:showWhenLocked': 'true', 'android:turnScreenOn': 'true', 'android:excludeFromRecents': 'true',
          'android:taskAffinity': '', 'android:theme': '@android:style/Theme.Material.NoActionBar',
        } });
      }
    }
    AndroidConfig.Permissions.addPermission(manifest, 'android.permission.USE_FULL_SCREEN_INTENT');
    AndroidConfig.Permissions.addPermission(manifest, 'android.permission.FOREGROUND_SERVICE');
    AndroidConfig.Permissions.addPermission(manifest, 'android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK');
    AndroidConfig.Permissions.addPermission(manifest, 'android.permission.WAKE_LOCK');
    return cfg;
  });
};
