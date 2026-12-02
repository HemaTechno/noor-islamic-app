import React, { useEffect, useRef, useState } from 'react';
import { View, Text, StyleSheet, TouchableOpacity, ScrollView } from 'react-native';
import { Magnetometer } from 'expo-sensors';
import { Coordinates, Qibla } from 'adhan';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Haptics from 'expo-haptics';
import { Screen, Glass } from '../components/Glass';
import { getCoords } from '../location';
import { colors, lazyStyles } from '../theme';
import { Icon } from '../components/Icon';
import Svg, { Circle, Line, G, Path, Polygon, Ellipse } from 'react-native-svg';

const OFFSET_KEY = 'qibla-offset';
const D = 272;
const C = D / 2;
const KAABA = { lat: 21.4225, lon: 39.8262 };
const km = (la: number, lo: number) => { const r = Math.PI / 180, dl = (KAABA.lat - la) * r, dn = (KAABA.lon - lo) * r; const x = Math.sin(dl / 2) ** 2 + Math.cos(la * r) * Math.cos(KAABA.lat * r) * Math.sin(dn / 2) ** 2; return Math.round(12742 * Math.asin(Math.sqrt(x))); };
const toAr = (n: number | string) => String(n).replace(/[0-9]/g, (d) => '٠١٢٣٤٥٦٧٨٩'[Number(d)]);

export default function QiblaScreen() {
  const [qibla, setQibla] = useState<number | null>(null);
  const [heading, setHeading] = useState<number | null>(null);
  const [msg, setMsg] = useState('');
  const [dist, setDist] = useState<number | null>(null);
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
      setDist(km(coords.latitude, coords.longitude));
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

  const ring = aligned ? '#3DDC97' : colors.gold;
  const ticks = Array.from({ length: 72 }, (_, i) => i * 5);
  const pt = (deg: number, r: number) => { const rad = ((deg - 90) * Math.PI) / 180; return { x: C + r * Math.cos(rad), y: C + r * Math.sin(rad) }; };
  const needle = heading === null ? 0 : delta;
  const tip = pt(needle, C - 34), tail = pt(needle + 180, 14);
  const wing1 = pt(needle - 90, 5), wing2 = pt(needle + 90, 5);
  const shown = heading === null ? '···' : `${toAr(Math.round(Math.abs(delta)))}°`;

  return (
    <Screen><ScrollView contentContainerStyle={s.wrap} showsVerticalScrollIndicator={false}>
      <View style={{ width: 200, height: 150, marginBottom: 6 }}>
        <Svg width={200} height={150} viewBox="0 0 200 180">
          {[98, 80, 62, 44].map((rx, k) => <Ellipse key={rx} cx={100} cy={148} rx={rx} ry={rx * 0.3} stroke={colors.gold} strokeOpacity={0.34 - k * 0.07} strokeWidth={1} fill="none" />)}
          <Polygon points="100,12 178,42 100,72 22,42" fill="#C9C6BC" />
          <Polygon points="100,12 178,42 100,72 22,42" fill="none" stroke="#6b6a63" strokeWidth={1.2} />
          <Polygon points="22,42 100,72 100,150 22,120" fill="#1D1D20" />
          <Polygon points="100,72 178,42 178,120 100,150" fill="#101012" />
          <Polygon points="22,68 100,98 100,110 22,80" fill={colors.gold} />
          <Polygon points="100,98 178,68 178,80 100,110" fill={colors.gold} opacity={0.85} />
          <Polygon points="22,104 100,134 100,150 22,120" fill="#9C8656" />
          <Polygon points="100,134 178,104 178,120 100,150" fill="#7F6D45" />
          <Polygon points="22,42 100,72 100,150 22,120" fill="none" stroke="rgba(255,255,255,0.12)" strokeWidth={1} />
          <Polygon points="100,72 178,42 178,120 100,150" fill="none" stroke="rgba(255,255,255,0.1)" strokeWidth={1} />
        </Svg>
      </View>

      <View style={s.stage}>
        <Svg width={D} height={D + 24} viewBox={`0 -24 ${D} ${D + 24}`} style={StyleSheet.absoluteFill} pointerEvents="none">
          <Path d={`M ${C - 11} -4 L ${C + 11} -4 L ${C} -22 Z`} fill={ring} />
          {aligned && <Circle cx={C} cy={C} r={C - 3} stroke={ring} strokeOpacity={0.25} strokeWidth={9} fill="none" />}
          {ticks.map((a) => {
            const major = a % 30 === 0;
            const p1 = pt(a, C - 4), p2 = pt(a, C - (major ? 22 : 13));
            return <Line key={a} x1={p1.x} y1={p1.y} x2={p2.x} y2={p2.y} stroke={major ? colors.text : colors.muted} strokeOpacity={major ? 0.85 : 0.45} strokeWidth={major ? 2.4 : 1} strokeLinecap="round" />;
          })}
          <G>
            <Polygon points={`${tip.x},${tip.y} ${wing1.x},${wing1.y} ${tail.x},${tail.y} ${wing2.x},${wing2.y}`} fill={ring} fillOpacity={0.9} />
          </G>
          <Circle cx={C} cy={C} r={6} fill={ring} />
          <Circle cx={C} cy={C} r={2.5} fill={colors.bgTop} />
        </Svg>
        {[0, 30, 60, 90, 120, 150, 180, 210, 240, 270, 300, 330].map((a) => {
          const p = pt(a, C - 42);
          return <Text key={a} allowFontScaling={false} style={[s.num, { left: p.x - 20, top: p.y - 10 }]}>{toAr(a)}</Text>;
        })}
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
  wrap: { flexGrow: 1, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 20, paddingTop: 6, paddingBottom: 130 },
  stage: { width: D, height: D, marginTop: 26, marginBottom: 10 },
  num: { position: 'absolute', width: 40, height: 20, textAlign: 'center', color: colors.muted, fontSize: 13, lineHeight: 20 },
  deg: { fontSize: 44, fontWeight: '300', color: colors.text, marginTop: 4 },
  state: { fontSize: 15, color: colors.text, marginTop: 0, textAlign: 'center' },
  info: { fontSize: 12, color: colors.muted, marginTop: 8, marginBottom: 14, textAlign: 'center' },
  cal: { flexDirection: 'row-reverse', alignItems: 'center', gap: 12, width: '100%', paddingVertical: 10, paddingHorizontal: 14 },
  calBtn: { width: 36, height: 36, borderRadius: 18, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  calTitle: { color: colors.text, fontSize: 13.5 },
  note: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 10, lineHeight: 18, paddingHorizontal: 6 },
}));
