import React, { useEffect, useRef, useState } from 'react';
import { View, Text, StyleSheet, TouchableOpacity } from 'react-native';
import { Magnetometer } from 'expo-sensors';
import { Coordinates, Qibla } from 'adhan';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Haptics from 'expo-haptics';
import { Screen, Glass } from '../components/Glass';
import { getCoords } from '../location';
import { colors, lazyStyles } from '../theme';
import { Icon } from '../components/Icon';

const OFFSET_KEY = 'qibla-offset';
const D = 300;

export default function QiblaScreen() {
  const [qibla, setQibla] = useState<number | null>(null);
  const [heading, setHeading] = useState<number | null>(null);
  const [msg, setMsg] = useState('');
  const [offset, setOffset] = useState(0);
  const smooth = useRef<number | null>(null);
  const wasAligned = useRef(false);

  useEffect(() => { AsyncStorage.getItem(OFFSET_KEY).then((v) => v && setOffset(Number(v) || 0)); }, []);

  useEffect(() => {
    let sub: any = null;
    let alive = true;
    (async () => {
      const { coords, source } = await getCoords();
      if (source !== 'gps') setMsg(source === 'saved' ? 'بنستخدم آخر موقع محفوظ' : 'الموقع مش متاح، بنستخدم القاهرة');
      setQibla(Qibla(new Coordinates(coords.latitude, coords.longitude)));
      const ok = await Magnetometer.isAvailableAsync().catch(() => false);
      if (!ok) { if (alive) setMsg('جهازك مافيهوش بوصلة. استخدم الزاوية المكتوبة تحت.'); return; }
      Magnetometer.setUpdateInterval(100);
      sub = Magnetometer.addListener(({ x, y }) => {
        const raw = (Math.atan2(y, x) * 180) / Math.PI - 90;
        const cur = (raw + 360) % 360;
        const prev = smooth.current;
        if (prev === null) smooth.current = cur;
        else {
          let d = cur - prev;
          if (d > 180) d -= 360;
          if (d < -180) d += 360;
          smooth.current = (prev + d * 0.22 + 360) % 360;
        }
        if (alive) setHeading(smooth.current);
      });
    })();
    return () => { alive = false; if (sub) sub.remove(); };
  }, []);

  const target = qibla === null ? 0 : (qibla + offset + 360) % 360;
  const h = heading === null ? 0 : heading;
  const delta = ((target - h + 540) % 360) - 180;
  const aligned = heading !== null && Math.abs(delta) < 3;

  useEffect(() => {
    if (aligned && !wasAligned.current) Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    wasAligned.current = aligned;
  }, [aligned]);

  const nudge = (d: number) => {
    const v = Math.max(-90, Math.min(90, offset + d));
    setOffset(v);
    AsyncStorage.setItem(OFFSET_KEY, String(v));
    Haptics.selectionAsync();
  };

  return (
    <Screen><View style={s.wrap}>
      <View style={s.stage}>
        <View style={[s.dial, aligned && { borderColor: colors.primary }]}>
          <View style={[StyleSheet.absoluteFill, { transform: [{ rotate: `${-h}deg` }] }]}>
            {Array.from({ length: 36 }).map((_, i) => (
              <View key={i} style={[s.tickLayer, { transform: [{ rotate: `${i * 10}deg` }] }]} pointerEvents="none">
                <View style={[s.tick, i % 9 === 0 && s.tickMajor]} />
              </View>
            ))}
            {[{ a: 0, l: 'ش' }, { a: 90, l: 'ق' }, { a: 180, l: 'ج' }, { a: 270, l: 'غ' }].map((c) => (
              <View key={c.l} style={[s.tickLayer, { transform: [{ rotate: `${c.a}deg` }] }]} pointerEvents="none">
                <Text style={[s.card, c.l === 'ش' && { color: colors.text }]}>{c.l}</Text>
              </View>
            ))}
            <View style={[s.needleLayer, { transform: [{ rotate: `${target}deg` }] }]} pointerEvents="none">
              <View style={[s.needle, aligned && { backgroundColor: colors.primary }]} />
              <View style={[s.arrowHead, aligned && { borderBottomColor: colors.primary }]} />
              <View style={[s.kaaba, aligned && { borderColor: colors.primary }]}>
                <Icon name="cube" size={17} color={aligned ? colors.primary : colors.gold} stroke={2} />
              </View>
            </View>
          </View>

          <View style={[s.topMark, aligned && { backgroundColor: colors.primary }]} pointerEvents="none" />
          <View style={s.center} pointerEvents="none">
            <Text style={s.deg} maxFontSizeMultiplier={1.1}>{qibla === null ? '···' : `${Math.round(target)}°`}</Text>
            <Text style={[s.state, aligned && { color: colors.primary }]} maxFontSizeMultiplier={1.1}>
              {heading === null ? 'جاري قراءة البوصلة' : aligned ? 'أنت في اتجاه القبلة' : 'لفّ الهاتف ببطء'}
            </Text>
          </View>
        </View>
      </View>

      <View style={s.meta}>
        <View style={s.pill}>
          <Icon name="qibla" size={15} color={colors.gold} />
          <Text style={s.pillTxt}>{qibla === null ? '···' : `${Math.round(qibla)}° من الشمال`}</Text>
        </View>
        <View style={s.pill}>
          <Icon name="compass" size={15} color={colors.muted} />
          <Text style={s.pillTxt}>{heading === null ? '···' : `${Math.round(h)}°`}</Text>
        </View>
      </View>

      <Glass style={s.cal}>
        <TouchableOpacity onPress={() => nudge(-2)} style={s.calBtn} hitSlop={8}>
          <Icon name="minus" size={16} color={colors.text} />
        </TouchableOpacity>
        <View style={{ flex: 1, alignItems: 'center' }}>
          <Text style={s.calTitle}>ضبط يدوي {offset > 0 ? `+${offset}°` : `${offset}°`}</Text>
          <Text style={s.calSub}>لو السهم مايل عن الحقيقة عدّله مرة واحدة وهيتحفظ</Text>
        </View>
        <TouchableOpacity onPress={() => nudge(2)} style={s.calBtn} hitSlop={8}>
          <Icon name="plus" size={16} color={colors.text} />
        </TouchableOpacity>
      </Glass>

      {!!msg && <Text style={s.note}>{msg}</Text>}
      <Text style={s.note}>امسك الهاتف أفقي، بعيد عن المعادن، وحرّكه على شكل ٨ لو البوصلة مش ثابتة</Text>
    </View></Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  wrap: { flex: 1, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 20, paddingBottom: 20 },
  stage: { alignItems: 'center', justifyContent: 'center', marginBottom: 22 },
  dial: {
    width: D, height: D, borderRadius: D / 2, borderWidth: 2, borderColor: colors.glassBorder,
    backgroundColor: colors.glass, alignItems: 'center', justifyContent: 'center',
  },
  tickLayer: { position: 'absolute', width: D - 4, height: D - 4, alignItems: 'center' },
  tick: { width: 1.5, height: 7, marginTop: 9, borderRadius: 1, backgroundColor: 'rgba(255,255,255,0.16)' },
  tickMajor: { width: 2.5, height: 13, backgroundColor: 'rgba(255,255,255,0.38)' },
  card: { marginTop: 22, fontSize: 13, fontWeight: '700', color: colors.muted },
  needleLayer: { position: 'absolute', width: D - 4, height: D - 4, alignItems: 'center' },
  needle: { width: 2, height: 74, marginTop: 30, borderRadius: 1, backgroundColor: colors.gold, opacity: 0.75 },
  arrowHead: {
    width: 0, height: 0, marginTop: -2, backgroundColor: 'transparent',
    borderLeftWidth: 6, borderRightWidth: 6, borderBottomWidth: 11,
    borderLeftColor: 'transparent', borderRightColor: 'transparent', borderBottomColor: colors.gold,
  },
  kaaba: {
    width: 38, height: 38, borderRadius: 19, marginTop: 6, alignItems: 'center', justifyContent: 'center',
    backgroundColor: colors.glassStrong, borderWidth: 1.5, borderColor: colors.gold,
  },
  topMark: { position: 'absolute', top: -1, width: 4, height: 18, borderRadius: 2, backgroundColor: colors.text },
  center: { alignItems: 'center', paddingHorizontal: 46 },
  deg: { fontSize: 44, fontWeight: '300', color: colors.text, fontVariant: ['tabular-nums'] },
  state: { fontSize: 12, color: colors.muted, marginTop: 2, textAlign: 'center' },
  meta: { flexDirection: 'row-reverse', gap: 10, marginBottom: 16 },
  pill: {
    flexDirection: 'row-reverse', alignItems: 'center', gap: 6, paddingHorizontal: 12, paddingVertical: 7,
    borderRadius: 14, borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass,
  },
  pillTxt: { color: colors.text, fontSize: 12.5 },
  cal: { flexDirection: 'row-reverse', alignItems: 'center', gap: 12, width: '100%', paddingVertical: 12, paddingHorizontal: 14 },
  calBtn: { width: 36, height: 36, borderRadius: 18, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  calTitle: { color: colors.text, fontSize: 13.5 },
  calSub: { color: colors.muted, fontSize: 10.5, marginTop: 3, textAlign: 'center' },
  note: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 10, lineHeight: 18, paddingHorizontal: 6 },
}));
