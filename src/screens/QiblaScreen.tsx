import React, { useEffect, useState } from 'react';
import { View, Text, StyleSheet } from 'react-native';
import * as Location from 'expo-location';
import { Magnetometer } from 'expo-sensors';
import { Coordinates, Qibla } from 'adhan';
import { colors } from '../theme';

export default function QiblaScreen() {
  const [qibla, setQibla] = useState<number | null>(null);
  const [heading, setHeading] = useState(0);
  const [msg, setMsg] = useState('');

  useEffect(() => {
    (async () => {
      let lat = 30.0444, lon = 31.2357;
      try {
        const { status } = await Location.requestForegroundPermissionsAsync();
        if (status === 'granted') {
          const l = await Location.getCurrentPositionAsync({});
          lat = l.coords.latitude; lon = l.coords.longitude;
        } else setMsg('الموقع غير متاح، تم استخدام القاهرة');
      } catch { setMsg('الموقع غير متاح، تم استخدام القاهرة'); }
      setQibla(Qibla(new Coordinates(lat, lon)));
    })();
    Magnetometer.setUpdateInterval(100);
    const sub = Magnetometer.addListener(({ x, y }) => {
      let a = Math.atan2(y, x) * (180 / Math.PI) - 90;
      setHeading((a + 360) % 360);
    });
    return () => sub.remove();
  }, []);

  const rotation = qibla === null ? 0 : qibla - heading;
  const aligned = Math.abs(((rotation + 540) % 360) - 180) < 5;
  return (
    <View style={s.container}>
      <Text style={s.title}>اتجاه القبلة</Text>
      <View style={[s.dial, aligned && { borderColor: colors.primary }]}>
        <View style={{ transform: [{ rotate: `${rotation}deg` }], alignItems: 'center' }}>
          <Text style={s.arrow}>▲</Text>
          <Text style={s.kaaba}>🕋</Text>
        </View>
      </View>
      <Text style={s.deg}>{qibla === null ? '...' : `${Math.round(qibla)}° من الشمال`}</Text>
      {aligned && <Text style={s.ok}>أنت في اتجاه القبلة ✓</Text>}
      {!!msg && <Text style={s.muted}>{msg}</Text>}
      <Text style={s.muted}>أمسك الهاتف بشكل أفقي وبعيدًا عن المعادن</Text>
    </View>
  );
}

const s = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.bg, padding: 20, paddingTop: 60, alignItems: 'center' },
  title: { color: colors.gold, fontSize: 28, marginBottom: 30 },
  dial: { width: 260, height: 260, borderRadius: 130, borderWidth: 4, borderColor: colors.gold, justifyContent: 'center', alignItems: 'center', backgroundColor: colors.card },
  arrow: { color: colors.gold, fontSize: 40 },
  kaaba: { fontSize: 50, marginTop: 70 },
  deg: { color: colors.text, fontSize: 22, marginTop: 24 },
  ok: { color: colors.primary, fontSize: 18, marginTop: 8 },
  muted: { color: colors.muted, marginTop: 10, textAlign: 'center' },
});
