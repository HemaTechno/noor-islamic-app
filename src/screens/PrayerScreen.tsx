import React, { useEffect, useState } from 'react';
import { View, Text, StyleSheet, ActivityIndicator } from 'react-native';
import * as Location from 'expo-location';
import { Coordinates, CalculationMethod, PrayerTimes } from 'adhan';
import { colors } from '../theme';

const CAIRO = { latitude: 30.0444, longitude: 31.2357 };
const NAMES: Record<string, string> = {
  fajr: 'الفجر', sunrise: 'الشروق', dhuhr: 'الظهر', asr: 'العصر', maghrib: 'المغرب', isha: 'العشاء',
};

export default function PrayerScreen() {
  const [times, setTimes] = useState<PrayerTimes | null>(null);
  const [usedFallback, setUsedFallback] = useState(false);
  const [now, setNow] = useState(new Date());

  useEffect(() => {
    (async () => {
      let pos = CAIRO;
      try {
        const { status } = await Location.requestForegroundPermissionsAsync();
        if (status === 'granted') {
          const l = await Location.getCurrentPositionAsync({});
          pos = l.coords;
        } else setUsedFallback(true);
      } catch { setUsedFallback(true); }
      const params = CalculationMethod.Egyptian();
      setTimes(new PrayerTimes(new Coordinates(pos.latitude, pos.longitude), new Date(), params));
    })();
    const t = setInterval(() => setNow(new Date()), 1000);
    return () => clearInterval(t);
  }, []);

  if (!times) return <View style={s.center}><ActivityIndicator color={colors.gold} /></View>;

  const next = times.nextPrayer();
  const nextTime = next === 'none' ? null : times.timeForPrayer(next);
  const diff = nextTime ? Math.max(0, nextTime.getTime() - now.getTime()) : 0;
  const hh = String(Math.floor(diff / 3600000)).padStart(2, '0');
  const mm = String(Math.floor((diff % 3600000) / 60000)).padStart(2, '0');
  const ss = String(Math.floor((diff % 60000) / 1000)).padStart(2, '0');
  const fmt = (d: Date) => d.toLocaleTimeString('ar-EG', { hour: '2-digit', minute: '2-digit' });

  return (
    <View style={s.container}>
      <Text style={s.title}>مواقيت الصلاة</Text>
      {usedFallback && <Text style={s.muted}>الموقع غير متاح، تم استخدام القاهرة</Text>}
      {nextTime && (
        <View style={s.hero}>
          <Text style={s.muted}>الصلاة القادمة: {NAMES[next]}</Text>
          <Text style={s.countdown}>{hh}:{mm}:{ss}</Text>
        </View>
      )}
      {(['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'] as const).map((k) => (
        <View key={k} style={[s.row, next === k && s.rowActive]}>
          <Text style={s.time}>{fmt(times[k])}</Text>
          <Text style={s.name}>{NAMES[k]}</Text>
        </View>
      ))}
    </View>
  );
}

const s = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.bg, padding: 20, paddingTop: 60 },
  center: { flex: 1, backgroundColor: colors.bg, justifyContent: 'center' },
  title: { color: colors.gold, fontSize: 28, textAlign: 'center', marginBottom: 12 },
  muted: { color: colors.muted, textAlign: 'center' },
  hero: { backgroundColor: colors.card, borderRadius: 16, padding: 20, marginVertical: 16, alignItems: 'center' },
  countdown: { color: colors.text, fontSize: 44, fontVariant: ['tabular-nums'] },
  row: { flexDirection: 'row-reverse', justifyContent: 'space-between', backgroundColor: colors.card, padding: 16, borderRadius: 12, marginBottom: 8 },
  rowActive: { borderWidth: 1, borderColor: colors.gold },
  name: { color: colors.text, fontSize: 18 },
  time: { color: colors.gold, fontSize: 18 },
});
