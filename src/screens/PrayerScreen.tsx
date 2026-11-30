import React, { useEffect, useState } from 'react';
import { View, Text, StyleSheet, ActivityIndicator, Switch, ScrollView } from 'react-native';
import { Coordinates, CalculationMethod, PrayerTimes } from 'adhan';
import { Screen, Glass } from '../components/Glass';
import { getCoords, Coords } from '../location';
import { useAudioPlayer } from 'expo-audio';
import { PRAYER_NAMES, SOUNDS, alertsEnabled, getSoundId, schedulePrayerAlerts, setAlertsEnabled, setSoundId } from '../notifications';
import { colors } from '../theme';
import { canScheduleExact, openExactAlarmSettings } from '../native';

const PREVIEW: Record<string, any> = {
  adhan_1: require('../../assets/sounds/adhan_1.ogg'),
  adhan_2: require('../../assets/sounds/adhan_2.ogg'),
  adhan_3: require('../../assets/sounds/adhan_3.ogg'),
  adhan_4: require('../../assets/sounds/adhan_4.mp3'),
};

function hijri(d: Date) {
  try {
    return new Intl.DateTimeFormat('ar-SA-u-ca-islamic', { day: 'numeric', month: 'long', year: 'numeric' }).format(d);
  } catch { return ''; }
}

export default function PrayerScreen() {
  const [coords, setCoords] = useState<Coords | null>(null);
  const [times, setTimes] = useState<PrayerTimes | null>(null);
  const [source, setSource] = useState('');
  const [alerts, setAlerts] = useState(true);
  const [soundId, setSound] = useState('adhan_1');
  const [previewing, setPreviewing] = useState<string | null>(null);
  const player = useAudioPlayer(previewing ? PREVIEW[previewing] : null);
  const [now, setNow] = useState(new Date());

  useEffect(() => {
    (async () => {
      const { coords: c, source: src } = await getCoords();
      setCoords(c); setSource(src);
      setTimes(new PrayerTimes(new Coordinates(c.latitude, c.longitude), new Date(), CalculationMethod.Egyptian()));
      setAlerts(await alertsEnabled());
      setSound(await getSoundId());
      await schedulePrayerAlerts(c);
    })();
    const t = setInterval(() => setNow(new Date()), 1000);
    return () => clearInterval(t);
  }, []);

  useEffect(() => {
    if (previewing) { player.seekTo(0); player.play(); }
  }, [previewing]);

  if (!times || !coords) return <Screen><View style={s.center}><ActivityIndicator color={colors.gold} size="large" /></View></Screen>;

  // after Isha the next prayer is tomorrow's Fajr
  let next = times.nextPrayer();
  let nextTime: Date | null = next === 'none' ? null : times.timeForPrayer(next);
  if (!nextTime) {
    const tomorrow = new Date(now); tomorrow.setDate(now.getDate() + 1);
    const tt = new PrayerTimes(new Coordinates(coords.latitude, coords.longitude), tomorrow, CalculationMethod.Egyptian());
    next = 'fajr'; nextTime = tt.fajr;
  }
  const diff = Math.max(0, nextTime.getTime() - now.getTime());
  const p = (n: number) => String(n).padStart(2, '0');
  const countdown = `${p(Math.floor(diff / 3600000))}:${p(Math.floor((diff % 3600000) / 60000))}:${p(Math.floor((diff % 60000) / 1000))}`;
  const prevT = (() => {
    const all: number[] = [];
    for (const k of ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'] as const) all.push(times[k].getTime());
    const before = all.filter((x) => x <= now.getTime());
    return before.length ? before[before.length - 1] : nextTime.getTime() - 6 * 3600000;
  })();
  const progress = Math.min(1, Math.max(0, (now.getTime() - prevT) / Math.max(1, nextTime.getTime() - prevT)));
  const fmt = (d: Date) => d.toLocaleTimeString('ar-EG', { hour: '2-digit', minute: '2-digit' });

  return (
    <Screen>
      <ScrollView contentContainerStyle={s.container}>
        <Text style={s.brand}>بصيرة</Text>
        <Text style={s.date}>{hijri(now)}</Text>
        {source !== 'gps' && <Text style={s.muted}>{source === 'saved' ? 'آخر موقع محفوظ' : 'الموقع غير متاح، تم استخدام القاهرة'}</Text>}
        <Glass strong style={s.hero}>
          <Text style={s.muted}>الصلاة القادمة</Text>
          <Text style={s.heroName}>{PRAYER_NAMES[next]}</Text>
          <Text style={s.countdown}>{countdown}</Text>
          <View style={s.bar}><View style={[s.barFill, { width: `${Math.round(progress * 100)}%` }]} /></View>
        </Glass>
        {(['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'] as const).map((k) => (
          <Glass key={k} style={[s.row, next === k && s.rowActive]}>
            <Text style={s.time}>{fmt(times[k])}</Text>
            <Text style={[s.name, next === k && { color: colors.gold }]}>{PRAYER_NAMES[k]}</Text>
          </Glass>
        ))}
        <Glass style={{ marginBottom: 10 }}>
          <Text style={[s.name, { textAlign: 'right', marginBottom: 10 }]}>صوت الأذان</Text>
          <View style={{ flexDirection: 'row-reverse', flexWrap: 'wrap', gap: 8 }}>
            {SOUNDS.map((o) => (
              <Text key={o.id}
                onPress={async () => { setSound(o.id); await setSoundId(o.id, coords); if (o.file) { setPreviewing(null); setTimeout(() => setPreviewing(o.id), 50); } else { player.pause(); } }}
                style={[s.chip, soundId === o.id && s.chipOn]}>
                {o.label}
              </Text>
            ))}
          </View>
        </Glass>
        {!canScheduleExact() && (
          <Glass style={{ marginBottom: 10 }}>
            <Text style={[s.muted, { marginBottom: 8 }]}>لضبط الأذان على الدقيقة، اسمح بالمنبهات الدقيقة</Text>
            <Text onPress={openExactAlarmSettings} style={[s.chip, s.chipOn, { alignSelf: 'center' }]}>فتح الإعدادات</Text>
          </Glass>
        )}
        <Glass style={s.row}>
          <Switch
            value={alerts}
            trackColor={{ true: colors.primary, false: 'rgba(255,255,255,0.2)' }}
            thumbColor="#fff"
            onValueChange={async (v) => { setAlerts(v); await setAlertsEnabled(v, coords); }}
          />
          <Text style={s.name}>تنبيه وقت الصلاة</Text>
        </Glass>
        <Text style={s.credit}>
          الأذان: Aishatu98 و Adam-synagda (CC0)، Andrewler و Aaqib Azeez/Atcovi (CC BY-SA 4.0) عبر Wikimedia Commons
        </Text>
      </ScrollView>
    </Screen>
  );
}

const s = StyleSheet.create({
  container: { padding: 20, paddingTop: 64, paddingBottom: 40 },
  center: { flex: 1, justifyContent: 'center' },
  brand: { color: colors.gold, fontSize: 34, textAlign: 'center', fontWeight: '700' },
  date: { color: colors.text, textAlign: 'center', marginTop: 2, fontSize: 16 },
  muted: { color: colors.muted, textAlign: 'center', marginTop: 4 },
  hero: { alignItems: 'center', marginVertical: 18, paddingVertical: 24 },
  heroName: { color: colors.gold, fontSize: 30, marginTop: 4 },
  countdown: { color: colors.text, fontSize: 48, fontVariant: ['tabular-nums'], marginTop: 4 },
  row: { flexDirection: 'row-reverse', justifyContent: 'space-between', alignItems: 'center', marginBottom: 10, paddingVertical: 14 },
  bar: { height: 6, alignSelf: 'stretch', marginTop: 14, borderRadius: 3, backgroundColor: 'rgba(255,255,255,0.15)', overflow: 'hidden' },
  barFill: { height: 6, backgroundColor: colors.primary },
  rowActive: { borderColor: colors.gold },
  name: { color: colors.text, fontSize: 19 },
  time: { color: colors.gold, fontSize: 19 },
  chip: { color: colors.text, paddingHorizontal: 14, paddingVertical: 8, borderRadius: 16, borderWidth: 1, borderColor: 'rgba(255,255,255,0.25)', overflow: 'hidden', fontSize: 15 },
  chipOn: { backgroundColor: 'rgba(47,191,155,0.45)', borderColor: colors.primary },
  credit: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 8 },
});
