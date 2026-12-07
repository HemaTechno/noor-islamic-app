import React, { useEffect, useRef, useState } from 'react';
import { Animated } from 'react-native';
import { View, Text, StyleSheet, TouchableOpacity, ScrollView } from 'react-native';
import { Magnetometer, Accelerometer } from 'expo-sensors';
import { lowPass, headingFrom, smoothAngle, qiblaDelta, wedgePath, angDiff, V3 } from '../compass';
import { Coordinates, Qibla } from 'adhan';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Haptics from 'expo-haptics';
import { Screen, Glass } from '../components/Glass';
import { getCoords } from '../location';
import { colors, lazyStyles } from '../theme';
import { Icon } from '../components/Icon';
import Svg, { Circle, Line, Path, Polygon, Ellipse } from 'react-native-svg';

const OFFSET_KEY = 'qibla-offset';
const R = 126;
const S = R * 2 + 64;
const C = S / 2;
const KAABA = { lat: 21.4225, lon: 39.8262 };
const km = (la: number, lo: number) => { const r = Math.PI / 180, dl = (KAABA.lat - la) * r, dn = (KAABA.lon - lo) * r; const x = Math.sin(dl / 2) ** 2 + Math.cos(la * r) * Math.cos(KAABA.lat * r) * Math.sin(dn / 2) ** 2; return Math.round(12742 * Math.asin(Math.sqrt(x))); };
const toAr = (n: number | string) => String(n).replace(/[0-9]/g, (d) => '٠١٢٣٤٥٦٧٨٩'[Number(d)]);

const rad = (deg: number) => ((deg - 90) * Math.PI) / 180;
const pt = (deg: number, r: number) => ({ x: C + r * Math.cos(rad(deg)), y: C + r * Math.sin(rad(deg)) });

/** Fixed dial: ticks and numbers never move (0 at the top). Memoised so it is not redrawn on every sensor tick. */
const Dial = React.memo(function Dial() {
  const ticks = Array.from({ length: 72 }, (_, i) => i * 5);
  return (
    <>
      <Svg width={S} height={S} style={StyleSheet.absoluteFill} pointerEvents="none">
        {ticks.map((a) => {
          if (a === 0) return null;
          const major = a % 30 === 0;
          const p1 = pt(a, R - 4), p2 = pt(a, R - (major ? 20 : 12));
          return <Line key={a} x1={p1.x} y1={p1.y} x2={p2.x} y2={p2.y} stroke={colors.text} strokeOpacity={major ? 0.8 : 0.4} strokeWidth={major ? 2.2 : 1} strokeLinecap="round" />;
        })}
        <Line x1={C} y1={C - R + 4} x2={C} y2={C - R + 30} stroke={colors.text} strokeWidth={3.2} strokeLinecap="round" />
      </Svg>
      {[0, 30, 60, 90, 120, 150, 180, 210, 240, 270, 300, 330].map((a) => {
        const p = pt(a, R - 42);
        return <Text key={a} allowFontScaling={false} style={[s.num, { left: p.x - 20, top: p.y - 10 }]}>{toAr(a)}</Text>;
      })}
    </>
  );
});

function Kaaba({ opacity, rings }: { opacity: number; rings: boolean }) {
  return (
    <View style={{ width: 200, height: 150, marginBottom: 6, opacity }}>
      <Svg width={200} height={150} viewBox="0 0 200 180">
        {rings && [98, 80, 62, 44].map((rx, k) => <Ellipse key={rx} cx={100} cy={148} rx={rx} ry={rx * 0.3} stroke={colors.gold} strokeOpacity={0.4 - k * 0.08} strokeWidth={1} fill="none" />)}
        <Polygon points="100,12 178,42 100,72 22,42" fill="#C9C6BC" />
        <Polygon points="100,12 178,42 100,72 22,42" fill="none" stroke="#6b6a63" strokeWidth={1.2} />
        <Polygon points="22,42 100,72 100,150 22,120" fill="#1D1D20" />
        <Polygon points="100,72 178,42 178,120 100,150" fill="#101012" />
        <Polygon points="22,68 100,98 100,110 22,80" fill={colors.gold} />
        <Polygon points="100,98 178,68 178,80 100,110" fill={colors.gold} opacity={0.85} />
        <Polygon points="22,104 100,134 100,150 22,120" fill="#9C8656" />
        <Polygon points="100,134 178,104 178,120 100,150" fill="#7F6D45" />
      </Svg>
    </View>
  );
}

export default function QiblaScreen() {
  const [qibla, setQibla] = useState<number | null>(null);
  const [heading, setHeading] = useState<number | null>(null);
  const [msg, setMsg] = useState('');
  const [dist, setDist] = useState<number | null>(null);
  const [offset, setOffset] = useState(0);
  const smooth = useRef<number | null>(null);
  const accel = useRef<V3 | null>(null);
  const mag = useRef<V3 | null>(null);
  const wasAligned = useRef(false);
  const anim = useRef(new Animated.Value(0)).current; // arrow angle, driven straight from the sensor (no React render)
  const cont = useRef(0);
  const lastD = useRef<number | null>(null);
  const targetRef = useRef(0);
  const lastShown = useRef(-999);
  const lastAt = useRef(0);

  useEffect(() => { AsyncStorage.getItem(OFFSET_KEY).then((v) => v && setOffset(Number(v) || 0)); }, []);

  useEffect(() => {
    let subs: any[] = [];
    let alive = true;
    (async () => {
      const { coords, source } = await getCoords();
      if (source !== 'gps') setMsg(source === 'saved' ? 'بنستخدم آخر موقع محفوظ' : 'الموقع مش متاح، بنستخدم القاهرة');
      setQibla(Qibla(new Coordinates(coords.latitude, coords.longitude)));
      setDist(km(coords.latitude, coords.longitude));
      const ok = await Magnetometer.isAvailableAsync().catch(() => false);
      if (!ok) { if (alive) setMsg('جهازك مافيهوش بوصلة. استخدم الزاوية المكتوبة تحت.'); return; }
      const hasAcc = await Accelerometer.isAvailableAsync().catch(() => false);
      Magnetometer.setUpdateInterval(16);
      if (hasAcc) Accelerometer.setUpdateInterval(16);
      if (hasAcc) subs.push(Accelerometer.addListener((v: any) => { accel.current = lowPass(accel.current, v, 0.3); }));
      subs.push(Magnetometer.addListener((v: any) => {
        mag.current = lowPass(mag.current, v, 0.4);
        const m = mag.current as V3;
        // with the accelerometer: tilt-compensated; without it: flat-phone fallback
        let raw = accel.current ? headingFrom(accel.current, m) : null;
        if (raw === null) raw = (((Math.atan2(m.y, m.x) * 180) / Math.PI - 90) + 360) % 360;
        const next = smoothAngle(smooth.current, raw);
        if (next !== smooth.current) {
          smooth.current = next;
          const d = qiblaDelta(targetRef.current, next);
          if (lastD.current === null) cont.current = d; else cont.current += angDiff(lastD.current, d);
          lastD.current = d;
          anim.setValue(cont.current);
          const now = Date.now();
          if (alive && (now - lastAt.current > 60 || Math.abs(next - lastShown.current) > 6)) { lastAt.current = now; lastShown.current = next; setHeading(next); }
        }
      }));
    })();
    return () => { alive = false; subs.forEach((x) => x.remove()); };
  }, []);

  const target = qibla === null ? 0 : (qibla + offset + 360) % 360;
  targetRef.current = target;
  const h = heading === null ? 0 : heading;
  const delta = heading === null ? 0 : qiblaDelta(target, h);
  const ad = Math.abs(delta);
  const aligned = heading !== null && ad <= 5;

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

  const ring = aligned ? '#3DDC97' : colors.gold;
  const kOp = heading === null ? 0.2 : ad <= 5 ? 1 : ad >= 20 ? 0.2 : 1 - ((ad - 5) / 15) * 0.8;
  const wedge = heading === null ? '' : wedgePath(C, R - 22, delta);
  // arrow outside the tick ring, pointing outward, at the signed angle
  const shown = heading === null ? '···' : `${delta < 0 ? '-' : ''}${toAr(Math.round(ad))}°`;

  return (
    <Screen><ScrollView contentContainerStyle={s.wrap} showsVerticalScrollIndicator={false}>
      <Kaaba opacity={kOp} rings={aligned} />

      <View style={s.stage}>
        <Dial />
        <Svg width={S} height={S} style={StyleSheet.absoluteFill} pointerEvents="none">
          {aligned && <Circle cx={C} cy={C} r={R + 2} stroke={ring} strokeOpacity={0.3} strokeWidth={8} fill="none" />}
          {!!wedge && <Path d={wedge} fill={ring} fillOpacity={0.22} />}
          <Circle cx={C} cy={C} r={5.5} fill={ring} />
        </Svg>
        <Animated.View pointerEvents="none" style={[StyleSheet.absoluteFill, { opacity: heading === null ? 0 : 1, transform: [{ rotate: anim.interpolate({ inputRange: [-1, 1], outputRange: ['-1deg', '1deg'] }) }] }]}>
          <Svg width={S} height={S} pointerEvents="none">
            <Line x1={C} y1={C} x2={C} y2={C - (R - 24)} stroke={ring} strokeOpacity={0.55} strokeWidth={1.6} />
            <Polygon points={`${C},${C - (R + 26)} ${pt(-5.2, R + 9).x},${pt(-5.2, R + 9).y} ${pt(5.2, R + 9).x},${pt(5.2, R + 9).y}`} fill={ring} />
          </Svg>
        </Animated.View>
      </View>

      <Text style={[s.deg, aligned && { color: ring }]} maxFontSizeMultiplier={1.1}>{shown}</Text>
      <Text style={[s.state, aligned && { color: ring }]} maxFontSizeMultiplier={1.1}>
        {heading === null ? 'جاري قراءة البوصلة' : aligned ? 'انت في اتجاه القبلة' : 'زاوية الجهاز مع القبلة'}
      </Text>
      <Text style={s.info} maxFontSizeMultiplier={1.05}>
        {qibla === null ? '···' : `زاوية القبلة ${toAr(Math.round(target))}° من الشمال · ${dist === null ? '' : `المسافة لمكة ${toAr(dist)} كم`}`}
      </Text>

      <Glass style={s.cal}>
        <TouchableOpacity onPress={() => nudge(-2)} style={s.calBtn} hitSlop={8}>
          <Icon name="minus" size={16} color={colors.text} />
        </TouchableOpacity>
        <View style={{ flex: 1, alignItems: 'center' }}>
          <Text style={s.calTitle}>ضبط يدوي {offset > 0 ? `+${toAr(offset)}°` : `${toAr(offset)}°`}</Text>
        </View>
        <TouchableOpacity onPress={() => nudge(2)} style={s.calBtn} hitSlop={8}>
          <Icon name="plus" size={16} color={colors.text} />
        </TouchableOpacity>
      </Glass>

      {!!msg && <Text style={s.note}>{msg}</Text>}
    </ScrollView></Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  wrap: { flexGrow: 1, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 20, paddingTop: 6, paddingBottom: 150 },
  stage: { width: S, height: S, marginTop: 4, marginBottom: 0 },
  num: { position: 'absolute', width: 40, height: 20, textAlign: 'center', color: colors.muted, fontSize: 13, lineHeight: 20 },
  deg: { fontSize: 44, fontWeight: '300', color: colors.text, marginTop: 4 },
  state: { fontSize: 15, color: colors.text, marginTop: 0, textAlign: 'center' },
  info: { fontSize: 12, color: colors.muted, marginTop: 8, marginBottom: 14, textAlign: 'center' },
  cal: { flexDirection: 'row-reverse', alignItems: 'center', gap: 12, width: '100%', paddingVertical: 10, paddingHorizontal: 14 },
  calBtn: { width: 36, height: 36, borderRadius: 18, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  calTitle: { color: colors.text, fontSize: 13.5 },
  note: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 10, lineHeight: 18, paddingHorizontal: 6 },
}));
