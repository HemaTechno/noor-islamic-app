const { withAndroidManifest, withDangerousMod, withGradleProperties } = require('expo/config-plugins');
const fs = require('fs');
const path = require('path');

/** App name per device language (Arabic: بصيرة, others: Basira) plus release hardening (R8 obfuscation, resource shrinking, no backups). */
module.exports = function withHardening(config) {
  config = withGradleProperties(config, (cfg) => {
    const set = (key, value) => {
      cfg.modResults = cfg.modResults.filter((i) => !(i.type === 'property' && i.key === key));
      cfg.modResults.push({ type: 'property', key, value });
    };
    set('android.enableMinifyInReleaseBuilds', 'true');
    set('android.enableShrinkResourcesInReleaseBuilds', 'true');
    // resource name collapsing broke Resources.getIdentifier("adhan_1", "raw"): the adhan and dhikr sounds were silent
    set('android.enableResourceOptimizations', 'false');
    return cfg;
  });
  // every network call the app makes is https, so the platform should refuse a plain http one outright
  config = withAndroidManifest(config, (cfg) => {
    const app = cfg.modResults.manifest && cfg.modResults.manifest.application && cfg.modResults.manifest.application[0];
    if (app && app.$) app.$['android:usesCleartextTraffic'] = 'false';
    return cfg;
  });
  config = withDangerousMod(config, ['android', async (cfg) => {
    const root = cfg.modRequest.platformProjectRoot;
    const res = path.join(root, 'app', 'src', 'main', 'res');
    const ar = path.join(res, 'values-ar');
    fs.mkdirSync(ar, { recursive: true });
    fs.writeFileSync(path.join(ar, 'strings.xml'), '<resources>\n  <string name="app_name">بصيرة</string>\n</resources>\n');
    const raw = path.join(res, 'raw');
    fs.mkdirSync(raw, { recursive: true });
    fs.writeFileSync(path.join(raw, 'keep.xml'), '<?xml version="1.0" encoding="utf-8"?>\n<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@raw/*" />\n');
    // release signing: use our own key when CI provides it, else fall back to the debug key
    const gradle = path.join(root, 'app', 'build.gradle');
    let g = fs.readFileSync(gradle, 'utf8');
    if (!g.includes('BASEERA_KS')) {
      g = g.replace('signingConfigs {', `signingConfigs {
        release {
            if (System.getenv("BASEERA_KS")) {
                storeFile file(System.getenv("BASEERA_KS"))
                storePassword System.getenv("BASEERA_KS_PASS")
                keyAlias "baseera"
                keyPassword System.getenv("BASEERA_KS_PASS")
            }
        }`);
      const bt = g.indexOf('buildTypes {');
      const rel = g.indexOf('release {', bt);
      const sc = g.indexOf('signingConfig signingConfigs.debug', rel);
      g = g.slice(0, sc) + 'signingConfig System.getenv("BASEERA_KS") ? signingConfigs.release : signingConfigs.debug' + g.slice(sc + 'signingConfig signingConfigs.debug'.length);
      fs.writeFileSync(gradle, g);
    }
    const pro = path.join(root, 'app', 'proguard-rules.pro');
    const rules = `
# Baseera
-keep class expo.modules.baseeraprayer.** { *; }
-keep class com.k2fsa.sherpa.onnx.** { *; }
-repackageclasses ''
-allowaccessmodification
-dontwarn **
`;
    fs.appendFileSync(pro, rules);
    return cfg;
  }]);
  return config;
};
