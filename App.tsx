import React from 'react';
import { Text } from 'react-native';
import { StatusBar } from 'expo-status-bar';
import { NavigationContainer, DarkTheme } from '@react-navigation/native';
import { createBottomTabNavigator } from '@react-navigation/bottom-tabs';
import PrayerScreen from './src/screens/PrayerScreen';
import QuranScreen from './src/screens/QuranScreen';
import AzkarScreen from './src/screens/AzkarScreen';
import QiblaScreen from './src/screens/QiblaScreen';
import TasbihScreen from './src/screens/TasbihScreen';
import { colors } from './src/theme';

const Tab = createBottomTabNavigator();
const icon = (e: string) => () => <Text style={{ fontSize: 20 }}>{e}</Text>;

export default function App() {
  return (
    <NavigationContainer theme={{ ...DarkTheme, colors: { ...DarkTheme.colors, background: colors.bgTop, card: '#0B2B3A', primary: colors.gold } }}>
      <StatusBar style="light" />
      <Tab.Navigator screenOptions={{ headerShown: false, tabBarStyle: { position: 'absolute', backgroundColor: 'rgba(11,43,58,0.85)', borderTopColor: 'rgba(255,255,255,0.15)', height: 64, paddingBottom: 8 }, tabBarActiveTintColor: colors.gold, tabBarInactiveTintColor: colors.muted }}>
        <Tab.Screen name="Prayer" component={PrayerScreen} options={{ title: 'الصلاة', tabBarIcon: icon('🕌') }} />
        <Tab.Screen name="Quran" component={QuranScreen} options={{ title: 'القرآن', tabBarIcon: icon('📖') }} />
        <Tab.Screen name="Azkar" component={AzkarScreen} options={{ title: 'الأذكار', tabBarIcon: icon('🤲') }} />
        <Tab.Screen name="Qibla" component={QiblaScreen} options={{ title: 'القبلة', tabBarIcon: icon('🧭') }} />
        <Tab.Screen name="Tasbih" component={TasbihScreen} options={{ title: 'السبحة', tabBarIcon: icon('📿') }} />
      </Tab.Navigator>
    </NavigationContainer>
  );
}
