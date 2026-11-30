import React, { useEffect, useMemo, useRef, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet, Animated, ScrollView } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Haptics from 'expo-haptics';
import Svg, { Circle } from 'react-native-svg';
import { Screen, Glass } from '../components/Glass';
import { colors, lazyStyles } from '../theme';
import { Icon } from '../components/Icon';

const PHRASES = [
  { id: 'subhan', text: 'سبحان الله', hint: 'تسبيح' },
  { id: 'hamd', text: 'الحمد لله', hint: 'حمد' },
  { id: 'akbar', text: 'الله أكبر', hint: 'تكبير' },
  { id: 'tahlil', text: 'لا إله إلا الله', hint: 'تهليل' },
  { id: 'istighfar', text: 'أستغفر الله', hint: 'استغفار' },
  { id: 'salawat', text: 'اللهم صلِّ على محمد', hint: 'صلاة على النبي' },
];
const TARGETS = [33, 99, 100, 0];

const today = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
};

const SIZE = 258;
const R = 118;
const C = 2 * Math.PI * R;

export default function TasbihScreen() {
  const [idx, setIdx] = useState(0);
  const [target, setTarget] = useState(33);
  const [counts, setCounts] = useState<Record<string, number>>({});
  const [total, setTotal] = useState(0);
  const [rounds, setRounds] = useState(0);
  const [day, setDay] = useState(today());
  const scale = useRef(new Animated.Value(1)).current;
  const flash = useRef(new Animated.Value(0)).current;

  useEffect(() => {
    (async () => {
      const raw = await AsyncStorage.getItem('tasbih-v2');
      if (raw) {
        try {
          const p = JSON.parse(raw);
          setCounts(p.counts || {});
          setTotal(p.total || 0);
          setRounds(p.day === today() ? p.rounds || 0 : 0);
          if (p.target) setTarget(p.target);
        } catch {}
      }
    })();
  }, []);

  const save = (patch: any) => {
    const next = { counts, total, rounds, target, day, ...patch };
    setCounts(next.counts); setTotal(next.total); setRounds(next.rounds); setTarget(next.target);
    AsyncStorage.setItem('tasbih-v2', JSON.stringify(next));
  };

  const cur = PHRASES[idx];
  const n = counts[cur.id] || 0;
  const goal = target === 0 ? 0 : target;
  const progress = goal ? Math.min(1, (n % goal) / goal) : Math.min(1, (n % 33) / 33);
  const inRound = goal ? n % goal : n % 33;

  const tap = () => {
    Animated.sequence([
      Animated.timing(scale, { toValue: 0.94, duration: 70, useNativeDriver: true }),
      Animated.spring(scale, { toValue: 1, friction: 4, tension: 140, useNativeDriver: true }),
    ]).start();

    const nextN = n + 1;
    const hit = goal ? nextN % goal === 0 : nextN % 33 === 0;
    Haptics.impactAsync(hit ? Haptics.ImpactFeedbackStyle.Heavy : Haptics.ImpactFeedbackStyle.Light);
    if (hit) {
      Animated.sequence([
        Animated.timing(flash, { toValue: 1, duration: 120, useNativeDriver: true }),
        Animated.timing(flash, { toValue: 0, duration: 520, useNativeDriver: true }),
      ]).start();
    }
    const d = day === today() ? day : today();
    save({ counts: { ...counts, [cur.id]: nextN }, total: total + 1, rounds: rounds + (hit ? 1 : 0), day: d });
  };

  const reset = () => {
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Warning);
    save({ counts: { ...counts, [cur.id]: 0 } });
  };

  const totalFmt = useMemo(() => total.toLocaleString('en-US'), [total]);

  return (
    <Screen><ScrollView contentContainerStyle={s.container}>
      <Text style={s.title}>السبحة</Text>

      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={s.chips}>
        {PHRASES.map((p, i) => (
          <TouchableOpacity key={p.id} onPress={() => { setIdx(i); Haptics.selectionAsync(); }}
            style={[s.chip, i === idx && s.chipOn]}>
            <Text style={[s.chipTxt, i === idx && s.chipTxtOn]}>{p.text}</Text>
          </TouchableOpacity>
        ))}
      </ScrollView>

      <Text style={s.phrase}>{cur.text}</Text>

      <Animated.View style={{ transform: [{ scale }] }}>
        <TouchableOpacity activeOpacity={0.9} onPress={tap} onLongPress={reset} delayLongPress={700} style={s.circle}>
          <Svg width={SIZE} height={SIZE} style={StyleSheet.absoluteFill}>
            <Circle cx={SIZE / 2} cy={SIZE / 2} r={R} stroke={colors.glassBorder} strokeWidth={10} fill="none" />
            <Circle
              cx={SIZE / 2} cy={SIZE / 2} r={R}
              stroke={colors.gold} strokeWidth={10} fill="none" strokeLinecap="round"
              strokeDasharray={`${C}`}
              strokeDashoffset={C * (1 - progress)}
              transform={`rotate(-90 ${SIZE / 2} ${SIZE / 2})`}
            />
          </Svg>
          <Animated.View style={[s.flash, { opacity: flash }]} pointerEvents="none" />
          <Text style={s.count} maxFontSizeMultiplier={1.1}>{n}</Text>
          <Text style={s.countSub} maxFontSizeMultiplier={1.1}>
            {goal ? `${inRound} / ${goal}` : `${inRound} / 33`}
          </Text>
        </TouchableOpacity>
      </Animated.View>

      <Text style={s.tapHint}>اضغط للتسبيح · اضغط مطوّل لتصفير الذكر</Text>

      <View style={s.targets}>
        {TARGETS.map((t) => (
          <TouchableOpacity key={t} onPress={() => { save({ target: t }); Haptics.selectionAsync(); }}
            style={[s.tBtn, target === t && s.tBtnOn]}>
            <Text style={[s.tTxt, target === t && s.tTxtOn]}>{t === 0 ? '∞' : t}</Text>
          </TouchableOpacity>
        ))}
      </View>

      <View style={s.statsRow}>
        <Glass style={s.stat}>
          <Icon name="repeat" size={18} color={colors.primary} />
          <Text style={s.statNum}>{rounds}</Text>
          <Text style={s.statLbl}>جولات النهارده</Text>
        </Glass>
        <Glass style={s.stat}>
          <Icon name="tasbih" size={18} color={colors.gold} />
          <Text style={s.statNum}>{totalFmt}</Text>
          <Text style={s.statLbl}>الإجمالي الكلي</Text>
        </Glass>
      </View>
    </ScrollView></Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { alignItems: 'center', paddingTop: 52, paddingBottom: 140 },
  title: { color: colors.text, fontSize: 26, fontWeight: '700', marginBottom: 14 },
  chips: { flexDirection: 'row-reverse', gap: 8, paddingHorizontal: 20, paddingVertical: 4 },
  chip: { paddingHorizontal: 14, paddingVertical: 8, borderRadius: 18, borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  chipOn: { backgroundColor: colors.primary, borderColor: colors.primary },
  chipTxt: { color: colors.muted, fontSize: 13 },
  chipTxtOn: { color: '#04140F', fontWeight: '700' },
  phrase: { color: colors.gold, fontSize: 26, marginTop: 22, marginBottom: 10, textAlign: 'center', paddingHorizontal: 20 },
  circle: { width: SIZE, height: SIZE, alignItems: 'center', justifyContent: 'center', borderRadius: SIZE / 2 },
  flash: { position: 'absolute', top: 0, left: 0, right: 0, bottom: 0, borderRadius: SIZE / 2, backgroundColor: colors.gold },
  count: { color: colors.text, fontSize: 78, fontWeight: '200', fontVariant: ['tabular-nums'] },
  countSub: { color: colors.muted, fontSize: 14, marginTop: -6, fontVariant: ['tabular-nums'] },
  tapHint: { color: colors.muted, fontSize: 12, marginTop: 14 },
  targets: { flexDirection: 'row-reverse', gap: 10, marginTop: 18 },
  tBtn: { width: 54, height: 40, borderRadius: 14, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  tBtnOn: { backgroundColor: colors.gold, borderColor: colors.gold },
  tTxt: { color: colors.muted, fontSize: 15, fontWeight: '600' },
  tTxtOn: { color: '#1A1305' },
  statsRow: { flexDirection: 'row-reverse', gap: 12, marginTop: 22, paddingHorizontal: 20 },
  stat: { flex: 1, alignItems: 'center', paddingVertical: 14, minWidth: 130 },
  statNum: { color: colors.text, fontSize: 22, fontWeight: '600', marginTop: 6, fontVariant: ['tabular-nums'] },
  statLbl: { color: colors.muted, fontSize: 11, marginTop: 2 },
}));
