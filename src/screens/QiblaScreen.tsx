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
import Svg, { Circle, Line, G, Path, Defs, RadialGradient, Stop, Text as SText } from 'react-native-svg';

const OFFSET_KEY = 'qibla-offset';
const D = 310;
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

  const ring = aligned ? colors.primary : colors.gold;
  const ticks = Array.from({ length: 72 }, (_, i) => i * 5);
  const cardinals = [{ a: 0, l: 'ش' }, { a: 90, l: 'ق' }, { a: 180, l: 'ج' }, { a: 270, l: 'غ' }];
  const pt = (deg: number, r: number) => { const rad = ((deg - 90) * Math.PI) / 180; return { x: C + r * Math.cos(rad), y: C + r * Math.sin(rad) }; };
  const kp = pt(target, 119);

  return (
    <Screen><View style={s.wrap}>
      <View style={s.stage}>
        <Svg width={D} height={D} style={StyleSheet.absoluteFill} pointerEvents="none">
          <Defs>
            <RadialGradient id="disc" cx="50%" cy="50%" r="50%">
              <Stop offset="0" stopColor={colors.primary} stopOpacity="0.16" />
              <Stop offset="0.7" stopColor={colors.primary} stopOpacity="0.05" />
              <Stop offset="1" stopColor="#FFFFFF" stopOpacity="0.04" />
            </RadialGradient>
          </Defs>
          <Circle cx={C} cy={C} r={C - 3} fill="url(#disc)" />
          {aligned && <Circle cx={C} cy={C} r={C - 3} stroke={colors.primary} strokeOpacity={0.25} strokeWidth={9} fill="none" />}
          <Circle cx={C} cy={C} r={C - 3} stroke={ring} strokeOpacity={aligned ? 0.95 : 0.55} strokeWidth={1.6} fill="none" />
          <Circle cx={C} cy={C} r={C - 40} stroke="rgba(255,255,255,0.14)" strokeWidth={1} fill="none" />
          <Circle cx={C} cy={C} r={62} fill={colors.glassStrong} stroke="rgba(255,255,255,0.18)" strokeWidth={1} />
          <Path d={`M ${C - 9} 9 L ${C + 9} 9 L ${C} 26 Z`} fill={ring} />
        </Svg>
        <View style={[StyleSheet.absoluteFill, { transform: [{ rotate: `${-h}deg` }] }]} pointerEvents="none">
          <Svg width={D} height={D}>
            {ticks.map((a) => {
              const major = a % 30 === 0;
              const p1 = pt(a, C - 8), p2 = pt(a, C - (major ? 22 : 15));
              return <Line key={a} x1={p1.x} y1={p1.y} x2={p2.x} y2={p2.y} stroke={major ? 'rgba(255,255,255,0.55)' : 'rgba(255,255,255,0.2)'} strokeWidth={major ? 2 : 1} strokeLinecap="round" />;
            })}
            {cardinals.map((c) => {
              const p = pt(c.a, C - 52);
              return <SText key={c.l} x={p.x} y={p.y + 5} fontSize={c.a === 0 ? 17 : 14} fontWeight="700" fill={c.a === 0 ? colors.gold : colors.muted} textAnchor="middle">{c.l}</SText>;
            })}
            {[30, 60, 120, 150, 210, 240, 300, 330].map((a) => {
              const p = pt(a, C - 52);
              return <SText key={a} x={p.x} y={p.y + 3.5} fontSize={9.5} fill="rgba(255,255,255,0.38)" textAnchor="middle">{toAr(a)}</SText>;
            })}
            {qibla !== null && (
              <G>
                <Line x1={C} y1={C - 64} x2={kp.x} y2={kp.y} stroke={ring} strokeOpacity={0.85} strokeWidth={1.6} strokeDasharray="2 5" strokeLinecap="round" transform={`rotate(0 ${C} ${C})`} />
                <Circle cx={kp.x} cy={kp.y} r={15} fill={colors.glassStrong} stroke={ring} strokeWidth={1.6} />
              </G>
            )}
          </Svg>
          {qibla !== null && (
            <View style={{ position: 'absolute', left: kp.x - 9, top: kp.y - 9, width: 18, height: 18, alignItems: 'center', justifyContent: 'center', transform: [{ rotate: `${h}deg` }] }}>
              <Icon name="cube" size={16} color={ring} stroke={2} />
            </View>
          )}
        </View>
        <View style={s.center} pointerEvents="none">
          <Text style={s.deg} maxFontSizeMultiplier={1.1}>{heading === null ? '···' : `${toAr(Math.round(h))}°`}</Text>
          <Text style={[s.state, aligned && { color: colors.primary }]} maxFontSizeMultiplier={1.1}>
            {heading === null ? 'جاري قراءة البوصلة' : aligned ? 'اتجاه القبلة' : delta > 0 ? 'لفّ لليمين' : 'لفّ لليسار'}
          </Text>
        </View>
      </View>

      <View style={s.meta}>
        <Glass style={s.tile}>
          <Text style={s.tileLbl}>زاوية القبلة</Text>
          <Text style={s.tileVal}>{qibla === null ? '···' : `${toAr(Math.round(target))}°`}</Text>
        </Glass>
        <Glass style={s.tile}>
          <Text style={s.tileLbl}>المسافة لمكة</Text>
          <Text style={s.tileVal}>{dist === null ? '···' : `${toAr(dist)} كم`}</Text>
        </Glass>
      </View>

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
    </View></Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  wrap: { flex: 1, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 20, paddingBottom: 20 },
  stage: { width: D, height: D, alignItems: 'center', justifyContent: 'center', marginBottom: 22 },
  center: { alignItems: 'center', justifyContent: 'center', width: 120 },
  deg: { fontSize: 34, fontWeight: '300', color: colors.text },
  state: { fontSize: 12, color: colors.muted, marginTop: 2, textAlign: 'center' },
  meta: { flexDirection: 'row-reverse', gap: 10, marginBottom: 12, width: '100%' },
  tile: { flex: 1, alignItems: 'center', paddingVertical: 12, paddingHorizontal: 8 },
  tileLbl: { color: colors.muted, fontSize: 11.5, marginBottom: 4 },
  tileVal: { color: colors.gold, fontSize: 20, fontWeight: '300' },
  cal: { flexDirection: 'row-reverse', alignItems: 'center', gap: 12, width: '100%', paddingVertical: 10, paddingHorizontal: 14 },
  calBtn: { width: 36, height: 36, borderRadius: 18, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  calTitle: { color: colors.text, fontSize: 13.5 },
  note: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 10, lineHeight: 18, paddingHorizontal: 6 },
}));
