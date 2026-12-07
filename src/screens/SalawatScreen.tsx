import React, { useEffect, useRef, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet, Animated, ScrollView } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Haptics from 'expo-haptics';
import Svg, { Circle } from 'react-native-svg';
import { Screen, Glass } from '../components/Glass';
import { colors, lazyStyles } from '../theme';
import { Icon } from '../components/Icon';

const KEY = 'salawat-v2';
const OLD_TOTAL = 'salawat-total';
const TARGETS = [10, 33, 100, 0];
const SIZE = 258;
const R = 118;
const C = 2 * Math.PI * R;
const AR = '٠١٢٣٤٥٦٧٨٩';
const toAr = (n: number) => String(n).replace(/\d/g, (d) => AR[Number(d)]);
const today = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
};

type St = { count: number; total: number; todayN: number; day: string; target: number };

export default function SalawatScreen() {
  const [st, setSt] = useState<St>({ count: 0, total: 0, todayN: 0, day: today(), target: 33 });
  const ref = useRef(st);
  const loaded = useRef(false);
  const scale = useRef(new Animated.Value(1)).current;
  const flash = useRef(new Animated.Value(0)).current;

  const put = (n: St) => {
    ref.current = n;
    setSt(n);
    AsyncStorage.setItem(KEY, JSON.stringify(n)).catch(() => {});
  };

  useEffect(() => {
    (async () => {
      let n: St = { count: 0, total: 0, todayN: 0, day: today(), target: 33 };
      try {
        const raw = await AsyncStorage.getItem(KEY);
        if (raw) {
          const p = JSON.parse(raw);
          n = { count: p.count || 0, total: p.total || 0, todayN: p.day === today() ? p.todayN || 0 : 0, day: today(), target: p.target === 0 ? 0 : p.target || 33 };
        } else {
          const old = await AsyncStorage.getItem(OLD_TOTAL);
          if (old) n.total = Number(old) || 0;
        }
      } catch {}
      loaded.current = true;
      ref.current = n;
      setSt(n);
    })();
  }, []);

  const tap = () => {
    if (!loaded.current) return;
    const c = ref.current;
    const sameDay = c.day === today();
    const count = c.count + 1;
    const hit = c.target > 0 && count % c.target === 0;
    Animated.sequence([
      Animated.timing(scale, { toValue: 0.94, duration: 60, useNativeDriver: true }),
      Animated.spring(scale, { toValue: 1, friction: 4, tension: 140, useNativeDriver: true }),
    ]).start();
    Haptics.impactAsync(hit ? Haptics.ImpactFeedbackStyle.Heavy : Haptics.ImpactFeedbackStyle.Light);
    if (hit) {
      Animated.sequence([
        Animated.timing(flash, { toValue: 1, duration: 120, useNativeDriver: true }),
        Animated.timing(flash, { toValue: 0, duration: 520, useNativeDriver: true }),
      ]).start();
    }
    put({ ...c, count, total: c.total + 1, todayN: (sameDay ? c.todayN : 0) + 1, day: today() });
  };

  const reset = () => {
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Warning);
    put({ ...ref.current, count: 0 });
  };

  const setTarget = (t: number) => { Haptics.selectionAsync(); put({ ...ref.current, target: t }); };

  const inRound = st.target > 0 ? st.count % st.target : st.count % 100;
  const progress = st.target > 0 ? inRound / st.target : Math.min(1, inRound / 100);

  return (
    <Screen><ScrollView contentContainerStyle={s.container} showsVerticalScrollIndicator={false}>
      <Text style={s.phrase}>اللهم صلِّ وسلِّم على نبينا محمد ﷺ</Text>
      <Text style={s.hint}>اضغط على الدائرة للعد، واضغط مطولًا للتصفير</Text>

      <Animated.View style={{ transform: [{ scale }] }}>
        <TouchableOpacity activeOpacity={0.9} onPress={tap} onLongPress={reset} delayLongPress={700} style={s.circle}>
          <Svg width={SIZE} height={SIZE} style={StyleSheet.absoluteFill}>
            <Circle cx={SIZE / 2} cy={SIZE / 2} r={R} stroke={colors.glassBorder} strokeWidth={10} fill="none" />
            <Circle cx={SIZE / 2} cy={SIZE / 2} r={R} stroke={colors.gold} strokeWidth={10} fill="none" strokeLinecap="round"
              strokeDasharray={`${C}`} strokeDashoffset={C * (1 - progress)} transform={`rotate(-90 ${SIZE / 2} ${SIZE / 2})`} />
          </Svg>
          <Animated.View style={[s.flash, { opacity: flash }]} pointerEvents="none" />
          <Text style={s.count} maxFontSizeMultiplier={1.1}>{toAr(st.count)}</Text>
          {st.target > 0 && <Text style={s.countSub} maxFontSizeMultiplier={1.1}>{`${toAr(inRound)} / ${toAr(st.target)}`}</Text>}
        </TouchableOpacity>
      </Animated.View>

      <View style={s.targets}>
        {TARGETS.map((t) => (
          <TouchableOpacity key={t} onPress={() => setTarget(t)} style={[s.tBtn, st.target === t && s.tBtnOn]}>
            <Text style={[s.tTxt, st.target === t && s.tTxtOn]}>{t === 0 ? '∞' : toAr(t)}</Text>
          </TouchableOpacity>
        ))}
      </View>

      <View style={s.statsRow}>
        <Glass style={s.stat}>
          <Icon name="sparkles" size={18} color={colors.primary} />
          <Text style={s.statNum}>{toAr(st.todayN)}</Text>
          <Text style={s.statLbl}>النهارده</Text>
        </Glass>
        <Glass style={s.stat}>
          <Icon name="repeat" size={18} color={colors.gold} />
          <Text style={s.statNum}>{toAr(st.total)}</Text>
          <Text style={s.statLbl}>الإجمالي الكلي</Text>
        </Glass>
      </View>
    </ScrollView></Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { alignItems: 'center', paddingTop: 4, paddingBottom: 150 },
  phrase: { color: colors.gold, fontSize: 24, marginTop: 18, marginBottom: 6, textAlign: 'center', paddingHorizontal: 24, lineHeight: 38 },
  hint: { color: colors.muted, fontSize: 12, marginBottom: 16, textAlign: 'center' },
  circle: { width: SIZE, height: SIZE, alignItems: 'center', justifyContent: 'center', borderRadius: SIZE / 2 },
  flash: { position: 'absolute', top: 0, left: 0, right: 0, bottom: 0, borderRadius: SIZE / 2, backgroundColor: colors.gold },
  count: { color: colors.text, fontSize: 78, fontWeight: '200' },
  countSub: { color: colors.muted, fontSize: 14, marginTop: -6 },
  targets: { flexDirection: 'row-reverse', gap: 10, marginTop: 18 },
  tBtn: { width: 54, height: 40, borderRadius: 14, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  tBtnOn: { backgroundColor: colors.gold, borderColor: colors.gold },
  tTxt: { color: colors.muted, fontSize: 15, fontWeight: '600' },
  tTxtOn: { color: '#1A1305' },
  statsRow: { flexDirection: 'row-reverse', gap: 12, marginTop: 22, paddingHorizontal: 20 },
  stat: { flex: 1, alignItems: 'center', paddingVertical: 14, minWidth: 130 },
  statNum: { color: colors.text, fontSize: 22, fontWeight: '600', marginTop: 6 },
  statLbl: { color: colors.muted, fontSize: 11, marginTop: 2 },
}));
