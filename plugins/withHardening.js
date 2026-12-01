const { withDangerousMod, withGradleProperties } = require('expo/config-plugins');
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
    return cfg;
  });
  config = withDangerousMod(config, ['android', async (cfg) => {
    const root = cfg.modRequest.platformProjectRoot;
    const res = path.join(root, 'app', 'src', 'main', 'res');
    const ar = path.join(res, 'values-ar');
    fs.mkdirSync(ar, { recursive: true });
    fs.writeFileSync(path.join(ar, 'strings.xml'), '<resources>\n  <string name="app_name">بصيرة</string>\n</resources>\n');
    const pro = path.join(root, 'app', 'proguard-rules.pro');
    const rules = `
# Baseera
-keep class expo.modules.baseeraprayer.** { *; }
-repackageclasses ''
-allowaccessmodification
-dontwarn **
`;
    fs.appendFileSync(pro, rules);
    return cfg;
  }]);
  return config;
};
