import React, { useEffect, useState } from 'react';
import { Text, View, TouchableOpacity, StyleSheet, AppState, Animated } from 'react-native';
import { SafeAreaProvider, useSafeAreaInsets } from 'react-native-safe-area-context';
import { Icon, IconName } from './src/components/Icon';
import { StatusBar } from 'expo-status-bar';
import { NavigationContainer, DarkTheme, createNavigationContainerRef } from '@react-navigation/native';
import { createBottomTabNavigator } from '@react-navigation/bottom-tabs';
import PrayerScreen from './src/screens/PrayerScreen';
import QuranScreen from './src/screens/QuranScreen';
import AzkarScreen from './src/screens/AzkarScreen';
import ToolsScreen from './src/screens/ToolsScreen';
import RemindersScreen from './src/screens/RemindersScreen';
import SettingsScreen from './src/screens/SettingsScreen';
import GuideScreen from './src/screens/GuideScreen';
import { useGuideSeen } from './src/guide';
import { colors, applyThemeLive } from './src/theme';
import { AppBackground } from './src/components/Glass';
import { loadSettings, onSettings } from './src/settings';
import { WelcomeAndUpdate, useRemote } from './src/components/RemoteUI';
import { DialogHost } from './src/components/Dialog';
import { PermissionsGate } from './src/components/PermissionsGate';
import { RestorePrompt } from './src/components/RestorePrompt';
import { BackgroundGuide } from './src/components/BackgroundGuide';
import { initBackup } from './src/backup';
import { migrateLocalData, bootLog } from './src/secureStorage';
import { initDoneSync } from './src/doneSync';
import * as Font from 'expo-font';
import { pingInstallOnce } from './src/installPing';
import { takeRoute, refreshWidgets } from './src/native';
import * as SplashScreen from 'expo-splash-screen';

// Keep the native splash on screen until the first real frame is ready: one continuous
// start instead of splash -> loader -> app.
try { SplashScreen.preventAutoHideAsync().catch(() => {}); } catch {}

// Settings start loading before the first render, so the gate below is already warm.
const bootSettings = loadSettings().catch(() => null);

// One refined UI font everywhere (regular / semibold), applied to every <Text> that has no font of its own.
let uiFontReady = false;
try {
  const T: any = Text;
  if (typeof T.render === 'function' && !T.__uiPatched) {
    const orig = T.render;
    T.__uiPatched = true;
    T.render = function (...args: any[]) {
      const el = orig.apply(this, args);
      try {
        if (!uiFontReady || !el || !el.props) return el;
        const st: any = StyleSheet.flatten(el.props.style) || {};
        if (st.fontFamily) return el;
        const w = String(st.fontWeight || '400');
        const bold = w === 'bold' || parseInt(w, 10) >= 600;
        return React.cloneElement(el, { style: [el.props.style, { fontFamily: bold ? 'UIBold' : 'UIReg', fontWeight: 'normal' }] });
      } catch { return el; }
    };
  }
} catch {}

const navRef = createNavigationContainerRef<any>();
const Tab = createBottomTabNavigator();
const ICONS: Record<string, IconName> = { Prayer: 'mosque', Quran: 'book', Azkar: 'heart', Tools: 'compass', Reminders: 'bell', Settings: 'settings', Guide: 'info' };

/** Floating pill dock, same shape as the ScriptNest bottom bar. */
function Dock({ state, descriptors, navigation }: any) {
  const ins = useSafeAreaInsets();
  const guideSeen = useGuideSeen();
  // One highlight that glides to the tab you picked instead of a background that jumps.
  const [innerW, setInnerW] = React.useState(0);
  const n = state.routes.length;
  const slide = React.useRef(new Animated.Value(state.index)).current;
  React.useEffect(() => {
    Animated.spring(slide, { toValue: state.index, friction: 10, tension: 90, useNativeDriver: true }).start();
  }, [state.index, slide]);
  const itemW = innerW > 0 ? (innerW - 10 - (n - 1) * 2) / n : 0;
  const tx = slide.interpolate({ inputRange: [0, Math.max(1, n - 1)], outputRange: [0, -Math.max(1, n - 1) * itemW] });
  return (
    <View pointerEvents="box-none" style={[ds.wrap, { bottom: Math.max(12, ins.bottom + 4) }]}>
      <View style={[ds.pill, { backgroundColor: colors.tabBg, borderColor: colors.glassBorder }]}
        onLayout={(e) => setInnerW(e.nativeEvent.layout.width)}>
        {itemW > 0 && (
          <Animated.View pointerEvents="none" style={[ds.glow, { width: itemW, backgroundColor: colors.primary + '55', borderColor: colors.primary + '88', transform: [{ translateX: tx }] }]} />
        )}
        {state.routes.map((r: any, i: number) => {
          const on = state.index === i;
          const label = descriptors[r.key].options.title || r.name;
          return (
            <TouchableOpacity key={r.key} activeOpacity={0.8} style={[ds.item, on && itemW === 0 && { backgroundColor: colors.primary + '55', borderColor: colors.primary + '88' }]}
              onPress={() => { const e = navigation.emit({ type: 'tabPress', target: r.key, canPreventDefault: true }); if (!on && !e.defaultPrevented) navigation.navigate(r.name); }}>
              <Icon name={ICONS[r.name] || 'star'} size={20} color={on ? colors.gold : colors.text} />
              {r.name === 'Guide' && guideSeen === false && <View style={ds.badge} />}
              <Text style={{ color: on ? colors.gold : colors.muted, fontSize: 10, marginTop: 2 }} numberOfLines={1} maxFontSizeMultiplier={1.1}>{label}</Text>
            </TouchableOpacity>
          );
        })}
      </View>
    </View>
  );
}
const ds = StyleSheet.create({
  wrap: { position: 'absolute', left: 0, right: 0, alignItems: 'center' },
  pill: { flexDirection: 'row-reverse', width: '92%', maxWidth: 440, height: 60, padding: 5, borderRadius: 28, borderWidth: 1, elevation: 12 },
  glow: { position: 'absolute', top: 0, right: 0, height: 50, borderRadius: 23, borderWidth: 1 },
  item: { flex: 1, alignItems: 'center', justifyContent: 'center', borderRadius: 23, borderWidth: 1, borderColor: 'transparent' },
  badge: { position: 'absolute', top: 7, right: 13, width: 7, height: 7, borderRadius: 4, backgroundColor: colors.gold },
});

function BackupInit() { React.useEffect(() => { initDoneSync(); const t = setTimeout(() => { initBackup(); }, 1500); const m = setTimeout(() => { migrateLocalData(); }, 20000); return () => { clearTimeout(t); clearTimeout(m); }; }, []); return null; }

function InstallPing() { React.useEffect(() => { const t = setTimeout(() => { pingInstallOnce(); }, 5000); return () => clearTimeout(t); }, []); return null; }

export default function App() {
  const [ready, setReady] = useState(false);
  const [key, setKey] = useState(0);
  const { cfg } = useRemote();

  useEffect(() => {
    Font.loadAsync({ UIReg: require('./assets/fonts/UIReg.ttf'), UIBold: require('./assets/fonts/UIBold.ttf'), Ruqaa: require('./assets/fonts/Ruqaa.ttf'), Amiri: require('./assets/fonts/Amiri.ttf') })
      .then(() => { uiFontReady = true; setKey((k) => k + 1); }).catch(() => {});
  }, []);

  // A tapped notification asks for its own screen (azkar, wird, prayer times...) instead of the home tab.
  useEffect(() => {
    const go = () => {
      try {
        const r = takeRoute();
        if (!r) return;
        if (navRef.isReady()) navRef.navigate(r as never);
      } catch {}
    };
    const first = setTimeout(go, 400);
    const sub = AppState.addEventListener('change', (v) => { if (v === 'active') setTimeout(go, 300); });
    const t = setInterval(go, 10000);
    return () => { clearTimeout(first); sub.remove(); clearInterval(t); };
  }, []);

  useEffect(() => {
    bootLog('app mounted');
    let done = false;
    const go = (why: string) => { if (done) return; done = true; bootLog('ready: ' + why); setReady(true); };
    bootSettings.then((s) => { if (s) { applyThemeLive(s.theme); setKey((k) => k + 1); } go('settings loaded'); }).catch(() => go('settings failed'));
    // The app opens even when a startup step never answers. A phone whose Keystore hangs used to
    // leave it on the splash for good; settings that arrive later still apply, the theme included.
    const cap = setTimeout(() => go('deadline'), 800);
    const guard = setTimeout(() => { SplashScreen.hideAsync().catch(() => {}); }, 4000);
    const off = onSettings((s) => { if (s.theme !== colors.id) { applyThemeLive(s.theme); setKey((k) => k + 1); } });
    return () => { clearTimeout(cap); clearTimeout(guard); off(); };
  }, []);

  // The widget is redrawn as soon as the app is up, and every time it comes back to the foreground,
  // so an update can never leave a stale card behind.
  useEffect(() => {
    if (!ready) return;
    const go = () => { try { refreshWidgets(); } catch {} };
    const t = setTimeout(go, 800);
    const sub = AppState.addEventListener('change', (v) => { if (v === 'active') go(); });
    return () => { clearTimeout(t); sub.remove(); };
  }, [ready]);

  // Hide the splash as soon as the app content is mounted.
  useEffect(() => {
    if (!ready) return;
    const t = setTimeout(() => { SplashScreen.hideAsync().catch(() => {}); }, 60);
    return () => clearTimeout(t);
  }, [ready]);

  if (!ready) return (
    <View style={{ flex: 1, backgroundColor: '#06201C', alignItems: 'center', justifyContent: 'center' }}>
      <View style={{ width: 74, height: 74, borderRadius: 37, alignItems: 'center', justifyContent: 'center', backgroundColor: 'rgba(79,227,191,0.10)', borderWidth: 1, borderColor: 'rgba(79,227,191,0.35)' }}>
        <Icon name="mosque" size={38} color="#4FE3BF" />
      </View>
      <Text style={{ color: '#9FE8D6', fontSize: 15, marginTop: 14, letterSpacing: 1 }}>بصيرة</Text>
    </View>
  );
  return (
    // The app has to provide the safe area itself. Without this the permission gate (the first
    // screen on a clean install, which reads the insets inside its Modal) threw
    // "No safe area value available" and the app came up to a blank screen.
    <SafeAreaProvider>
    <AppBackground key={key}>
    <NavigationContainer ref={navRef} theme={{ ...DarkTheme, colors: { ...DarkTheme.colors, background: 'transparent', card: colors.tabBg, primary: colors.gold, text: colors.text } }}>
      <StatusBar style={colors.light ? 'dark' : 'light'} />
      <Tab.Navigator tabBar={(p) => <Dock {...p} />} screenOptions={{ headerShown: false, sceneStyle: { backgroundColor: 'transparent' } } as any}>
        <Tab.Screen name="Prayer" component={PrayerScreen} options={{ title: 'الصلوات' }} />
        <Tab.Screen name="Quran" component={QuranScreen} options={{ title: 'القرآن' }} />
        <Tab.Screen name="Azkar" component={AzkarScreen} options={{ title: 'الأذكار' }} />
        <Tab.Screen name="Tools" component={ToolsScreen} options={{ title: 'أدوات' }} />
        <Tab.Screen name="Reminders" component={RemindersScreen} options={{ title: 'المنبهات' }} />
        <Tab.Screen name="Settings" component={SettingsScreen} options={{ title: 'الإعدادات' }} />
        <Tab.Screen name="Guide" component={GuideScreen} options={{ title: 'مرشد' }} />
      </Tab.Navigator>
      <WelcomeAndUpdate cfg={cfg} />
      <DialogHost />
      <BackupInit />
      <InstallPing />
      <RestorePrompt />
      <PermissionsGate />
      <BackgroundGuide />
    </NavigationContainer>
    </AppBackground>
    </SafeAreaProvider>
  );
}
