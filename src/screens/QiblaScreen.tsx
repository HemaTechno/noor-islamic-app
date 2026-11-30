import React, { useEffect, useState } from 'react';
import { View, Text, StyleSheet } from 'react-native';
import { Magnetometer } from 'expo-sensors';
import { Coordinates, Qibla } from 'adhan';
import { Screen, Glass } from '../components/Glass';
import { getCoords } from '../location';
import { colors, lazyStyles } from '../theme';
import { Icon, IconName, hasIcon } from '../components/Icon';

export default function QiblaScreen() {
  const [qibla, setQibla] = useState<number | null>(null);
  const [heading, setHeading] = useState(0);
  const [msg, setMsg] = useState('');

  useEffect(() => {
    (async () => {
      const { coords, source } = await getCoords();
      if (source !== 'gps') setMsg(source === 'saved' ? 'آخر موقع محفوظ' : 'الموقع غير متاح، تم استخدام القاهرة');
      const lat = coords.latitude, lon = coords.longitude;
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
    <Screen><View style={s.container}>
      <Text style={s.title}>اتجاه القبلة</Text>
      <Glass strong style={[s.dial, aligned && { borderColor: colors.primary }]}>
        <View style={{ transform: [{ rotate: `${rotation}deg` }], alignItems: 'center' }}>
          <Icon name="chevR" size={0} />
          <View style={{ transform: [{ rotate: '-90deg' }] }}><Icon name="chevR" size={34} color={colors.primary} stroke={2.4} /></View>
          <View style={{ marginTop: 6 }}><Icon name="cube" size={64} color={colors.gold} /></View>
        </View>
      </Glass>
      <Text style={s.deg}>{qibla === null ? '...' : `${Math.round(qibla)}° من الشمال`}</Text>
      {aligned && <Text style={s.ok}>أنت في اتجاه القبلة</Text>}
      {!!msg && <Text style={s.muted}>{msg}</Text>}
      <Text style={s.muted}>أمسك الهاتف بشكل أفقي وبعيدًا عن المعادن</Text>
    </View></Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { flex: 1, padding: 20, paddingTop: 60, alignItems: 'center' },
  title: { color: colors.gold, fontSize: 28, marginBottom: 30 },
  dial: { width: 260, height: 260, borderRadius: 130, borderWidth: 3, borderColor: colors.gold, justifyContent: 'center', alignItems: 'center', padding: 0 },
  arrow: { color: colors.gold, fontSize: 40 },
  kaaba: { fontSize: 50, marginTop: 70 },
  deg: { color: colors.text, fontSize: 22, marginTop: 24 },
  ok: { color: colors.primary, fontSize: 18, marginTop: 8 },
  muted: { color: colors.muted, marginTop: 10, textAlign: 'center' },
}));
