import React, { useEffect, useState } from 'react';
import { Text, View } from 'react-native';
import { StatusBar } from 'expo-status-bar';
import { NavigationContainer, DarkTheme } from '@react-navigation/native';
import { createBottomTabNavigator } from '@react-navigation/bottom-tabs';
import PrayerScreen from './src/screens/PrayerScreen';
import QuranScreen from './src/screens/QuranScreen';
import AzkarScreen from './src/screens/AzkarScreen';
import ToolsScreen from './src/screens/ToolsScreen';
import RemindersScreen from './src/screens/RemindersScreen';
import SettingsScreen from './src/screens/SettingsScreen';
import { colors, applyThemeLive } from './src/theme';
import { loadSettings, onSettings } from './src/settings';
import { WelcomeAndUpdate, useRemote } from './src/components/RemoteUI';

const Tab = createBottomTabNavigator();
const icon = (e: string) => ({ focused }: { focused: boolean }) => <Text style={{ fontSize: 20, opacity: focused ? 1 : 0.6 }}>{e}</Text>;

export default function App() {
  const [ready, setReady] = useState(false);
  const [key, setKey] = useState(0);
  const { cfg } = useRemote();

  useEffect(() => {
    loadSettings().then((s) => { applyThemeLive(s.theme); setReady(true); });
    return onSettings((s) => { if (s.theme !== colors.id) { applyThemeLive(s.theme); setKey((k) => k + 1); } });
  }, []);

  if (!ready) return <View style={{ flex: 1, backgroundColor: '#06201C' }} />;
  return (
    <NavigationContainer key={key} theme={{ ...DarkTheme, colors: { ...DarkTheme.colors, background: colors.bgTop, card: colors.tabBg, primary: colors.gold, text: colors.text } }}>
      <StatusBar style={colors.light ? 'dark' : 'light'} />
      <Tab.Navigator screenOptions={{
        headerShown: false,
        tabBarStyle: { position: 'absolute', left: 10, right: 10, bottom: 12, height: 66, paddingBottom: 8, paddingTop: 6, borderRadius: 26, backgroundColor: colors.tabBg, borderTopWidth: 0, elevation: 10 },
        tabBarLabelStyle: { fontSize: 11 },
        tabBarActiveTintColor: colors.gold,
        tabBarInactiveTintColor: colors.muted,
      }}>
        <Tab.Screen name="Prayer" component={PrayerScreen} options={{ title: 'الصلوات', tabBarIcon: icon('🕌') }} />
        <Tab.Screen name="Quran" component={QuranScreen} options={{ title: 'القرآن', tabBarIcon: icon('📖') }} />
        <Tab.Screen name="Azkar" component={AzkarScreen} options={{ title: 'الأذكار', tabBarIcon: icon('🤲') }} />
        <Tab.Screen name="Tools" component={ToolsScreen} options={{ title: 'أدوات', tabBarIcon: icon('🧭') }} />
        <Tab.Screen name="Reminders" component={RemindersScreen} options={{ title: 'المنبهات', tabBarIcon: icon('⏰') }} />
        <Tab.Screen name="Settings" component={SettingsScreen} options={{ title: 'الإعدادات', tabBarIcon: icon('⚙️') }} />
      </Tab.Navigator>
      <WelcomeAndUpdate cfg={cfg} />
    </NavigationContainer>
  );
}
