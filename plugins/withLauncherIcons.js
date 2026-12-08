const { withAndroidManifest } = require('expo/config-plugins');

// Four launcher icons the user can switch between from settings. Android can only do
// this with activity-alias entries, so the launcher entry is moved off MainActivity:
// every alias below is a launcher entry, and exactly one of them is enabled at a time.
// The app enables the chosen alias BEFORE disabling the others, so there is never a
// moment where the phone has no icon for the app.
const VARIANTS = [
  { name: 'IconDefault', mipmap: 'ic_baseera_a', enabled: true },
  { name: 'IconNavy', mipmap: 'ic_baseera_b', enabled: false },
  { name: 'IconBlack', mipmap: 'ic_baseera_c', enabled: false },
  { name: 'IconCream', mipmap: 'ic_baseera_d', enabled: false },
];

const MAIN = 'android.intent.action.MAIN';
const LAUNCHER = 'android.intent.category.LAUNCHER';

function isLauncherFilter(filter) {
  const actions = (filter.action || []).map((a) => a.$ && a.$['android:name']);
  const cats = (filter.category || []).map((c) => c.$ && c.$['android:name']);
  return actions.includes(MAIN) && cats.includes(LAUNCHER);
}

module.exports = function withLauncherIcons(config) {
  // the generated source manifest carries no package attribute (AGP adds it at merge time),
  // so the namespace has to come from the app config
  const pkg = (config.android && config.android.package) || 'com.hematechno.baseera';
  return withAndroidManifest(config, (cfg) => {
    const manifest = cfg.modResults.manifest;
    const app = manifest.application && manifest.application[0];
    if (!app) return cfg;

    // 1. the launcher entry must not stay on MainActivity, or the phone shows two icons
    for (const activity of app.activity || []) {
      if (!Array.isArray(activity['intent-filter'])) continue;
      const kept = activity['intent-filter'].filter((f) => !isLauncherFilter(f));
      if (kept.length) activity['intent-filter'] = kept;
      else delete activity['intent-filter'];
    }

    // 2. one alias per icon, the default one enabled
    const alias = (v) => ({
      $: {
        'android:name': `${pkg}.${v.name}`,
        'android:targetActivity': `${pkg}.MainActivity`,
        'android:icon': `@mipmap/${v.mipmap}`,
        'android:roundIcon': `@mipmap/${v.mipmap}`,
        'android:label': '@string/app_name',
        'android:enabled': v.enabled ? 'true' : 'false',
        'android:exported': 'true',
      },
      'intent-filter': [
        {
          action: [{ $: { 'android:name': MAIN } }],
          category: [{ $: { 'android:name': LAUNCHER } }],
        },
      ],
    });

    const existing = (app['activity-alias'] || []).filter((a) => !String(a.$ && a.$['android:name']).startsWith(`${pkg}.Icon`));
    app['activity-alias'] = [...existing, ...VARIANTS.map(alias)];
    return cfg;
  });
};
