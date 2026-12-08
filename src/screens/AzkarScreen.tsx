import React, { useEffect, useMemo, useState } from 'react';
import { View, Text, ScrollView, TouchableOpacity, StyleSheet, useWindowDimensions } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Haptics from 'expo-haptics';
import { azkar, azkarSource, Category } from '../data/azkar';
import { Screen, Glass } from '../components/Glass';
import { Title, useTopPad } from '../components/ui';
import { colors, lazyStyles } from '../theme';
import { Icon, IconName } from '../components/Icon';
import { StrokeCheck, TideBar } from '../components/motion';

const ICON: Record<string, IconName> = { morning: 'sunrise', evening: 'sunset', 'after-prayer': 'mosque', sleep: 'moon', wake: 'clock', salawat: 'sparkles', istighfar: 'heart', food: 'utensils', home: 'star', mosque: 'cube', travel: 'location', distress: 'leaf', tasbih: 'tasbih', karb: 'flame', istikharah: 'compass', debt: 'hand' };

const today = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
};
const KEY = () => `azkar-${today()}`;
type Store = Record<string, Record<string, number>>;

export default function AzkarScreen() {
  const topPad = useTopPad();
  const [cat, setCat] = useState<Category | null>(null);
  const { width } = useWindowDimensions();
  const tileW = Math.max(130, Math.floor((width - 32 - 12) / 2));
  const [store, setStore] = useState<Store>({});

  useEffect(() => {
    AsyncStorage.getItem(KEY()).then((v) => {
      if (!v) return;
      try { setStore(JSON.parse(v)); } catch {}
    });
  }, []);

  const write = (next: Store) => {
    setStore(next);
    AsyncStorage.setItem(KEY(), JSON.stringify(next));
  };

  const doneFor = (c: Category) => c.items.filter((_, i) => (store[c.id]?.[String(i)] || 0) >= c.items[i].count).length;
  const catDone = (c: Category) => doneFor(c) === c.items.length;

  const bump = (c: Category, i: number) => {
    const k = String(i);
    const cur = store[c.id]?.[k] || 0;
    if (cur >= c.items[i].count) return;
    const n = cur + 1;
    const finished = n >= c.items[i].count;
    Haptics.impactAsync(finished ? Haptics.ImpactFeedbackStyle.Medium : Haptics.ImpactFeedbackStyle.Light);
    const next = { ...store, [c.id]: { ...(store[c.id] || {}), [k]: n } };
    write(next);
    if (finished && c.items.every((it, j) => (next[c.id]?.[String(j)] || 0) >= it.count)) {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    }
  };

  const resetCat = (c: Category) => {
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Warning);
    write({ ...store, [c.id]: {} });
  };

  const completedCats = useMemo(() => azkar.filter((c) => catDone(c)).length, [store]);

  if (!cat) {
    return (
      <Screen>
        <ScrollView contentContainerStyle={[s.container, { paddingTop: topPad }]}>
          <Title icon="heart">الأذكار</Title>
          <View style={s.summary}>
            <Icon name="checkCircle" size={16} color={completedCats ? colors.primary : colors.muted} />
            <Text style={s.summaryTxt}>{completedCats} من {azkar.length} مكتمل النهارده</Text>
          </View>
          <View style={s.grid}>
            {azkar.map((c) => {
              const done = doneFor(c);
              const full = done === c.items.length;
              return (
                <View key={c.id} style={{ width: tileW, marginBottom: 12 }}>
                  <Glass style={[s.tile, full && { borderColor: colors.primary }]} onPress={() => setCat(c)}>
                    <Icon name={ICON[c.id] || 'heart'} size={30} color={full ? colors.primary : colors.gold} />
                    <Text style={s.tileText} numberOfLines={2} maxFontSizeMultiplier={1.15}>{c.title}</Text>
                    <View style={s.tileProg}>
                      <TideBar progress={done / c.items.length} height={4} color={full ? colors.primary : colors.gold} trackColor="transparent" />
                    </View>
                    <Text style={s.tileSub} numberOfLines={1} maxFontSizeMultiplier={1.15}>
                      {full ? 'تم ✓' : `${done} من ${c.items.length}`}
                    </Text>
                  </Glass>
                </View>
              );
            })}
          </View>
          <Text style={s.source}>المصدر: {azkarSource}</Text>
        </ScrollView>
      </Screen>
    );
  }

  const done = doneFor(cat);
  const pct = Math.round((done / cat.items.length) * 100);
  const allDone = done === cat.items.length;

  return (
    <Screen>
      <ScrollView contentContainerStyle={[s.container, { paddingTop: topPad, paddingBottom: 150 }]}>
        <TouchableOpacity onPress={() => setCat(null)} style={s.backRow}>
          <Icon name="chevR" size={18} color={colors.gold} />
          <Text style={s.back}>رجوع</Text>
        </TouchableOpacity>
        <View style={s.catHead}>
          <Icon name={ICON[cat.id] || 'heart'} size={26} color={colors.gold} />
          <Text style={[s.title, { marginBottom: 0 }]}>{cat.title}</Text>
        </View>

        <Glass style={s.progCard}>
          <View style={s.progRow}>
            <Text style={s.progTxt}>{allDone ? 'خلصت الأذكار كاملة' : `${done} من ${cat.items.length}`}</Text>
            <TouchableOpacity onPress={() => resetCat(cat)} style={s.resetBtn}>
              <Icon name="reset" size={14} color={colors.muted} />
              <Text style={s.resetTxt}>تصفير</Text>
            </TouchableOpacity>
          </View>
          <View style={s.progTrack}>
            <TideBar progress={pct / 100} height={5} color={allDone ? colors.primary : colors.gold} trackColor="transparent" />
          </View>
        </Glass>

        {cat.items.map((d, i) => {
          const got = store[cat.id]?.[String(i)] || 0;
          const left = Math.max(0, d.count - got);
          const isDone = left === 0;
          return (
            <Glass key={i} style={[s.card, isDone && s.cardDone]} onPress={() => bump(cat, i)}>
              <Text style={[s.text, isDone && { color: colors.muted }]}>{d.text}</Text>
              {!!d.note && <Text style={s.note}>{d.note}</Text>}
              <View style={s.cardFoot}>
                {isDone ? (
                  <View style={s.donePill}>
                    <StrokeCheck size={14} color={colors.primary} />
                    <Text style={s.doneTxt}>تم</Text>
                  </View>
                ) : (
                  <>
                    <View style={s.leftPill}>
                      <Text style={s.leftTxt}>المتبقي {left}</Text>
                    </View>
                    <View style={s.dots}>
                      {Array.from({ length: Math.min(d.count, 10) }).map((_, k) => (
                        <View key={k} style={[s.dot, k < Math.round((got / d.count) * Math.min(d.count, 10)) && s.dotOn]} />
                      ))}
                    </View>
                  </>
                )}
              </View>
            </Glass>
          );
        })}
      </ScrollView>
    </Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { padding: 16, paddingTop: 56, paddingBottom: 150 },
  title: { color: colors.text, fontSize: 26, textAlign: 'center', marginBottom: 14, fontWeight: '700' },
  back: { color: colors.gold, fontSize: 16 },
  backRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 4, alignSelf: 'flex-end', marginBottom: 6 },
  catHead: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'center', gap: 10, marginBottom: 14 },
  summary: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'center', gap: 6, marginBottom: 14 },
  summaryTxt: { color: colors.muted, fontSize: 13 },
  grid: { flexDirection: 'row-reverse', flexWrap: 'wrap', justifyContent: 'space-between' },
  tile: { minHeight: 136, paddingVertical: 14, paddingHorizontal: 10, alignItems: 'center', justifyContent: 'center' },
  tileText: { color: colors.text, fontSize: 17, textAlign: 'center', marginTop: 8 },
  tileProg: { height: 4, width: '70%', borderRadius: 2, backgroundColor: colors.glassBorder, marginTop: 10, overflow: 'hidden' },
  tileProgFill: { height: 4, borderRadius: 2 },
  tileSub: { color: colors.muted, fontSize: 11, marginTop: 6 },
  progCard: { paddingVertical: 12, paddingHorizontal: 14, marginBottom: 14 },
  progRow: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between' },
  progTxt: { color: colors.text, fontSize: 13 },
  resetBtn: { flexDirection: 'row-reverse', alignItems: 'center', gap: 4 },
  resetTxt: { color: colors.muted, fontSize: 12 },
  progTrack: { height: 5, borderRadius: 3, backgroundColor: colors.glassBorder, marginTop: 10, overflow: 'hidden' },
  progFill: { height: 5, borderRadius: 3 },
  card: { marginBottom: 12 },
  cardDone: { opacity: 0.55 },
  text: { color: colors.text, fontSize: 20, lineHeight: 36, textAlign: 'right' },
  cardFoot: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', marginTop: 10 },
  note: { color: colors.muted, fontSize: 13, lineHeight: 22, textAlign: 'right', marginTop: 8 },
  source: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 6, opacity: 0.7 },
  leftPill: { paddingHorizontal: 10, paddingVertical: 4, borderRadius: 10, backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  leftTxt: { color: colors.gold, fontSize: 12 },
  dots: { flexDirection: 'row-reverse', gap: 3 },
  dot: { width: 5, height: 5, borderRadius: 3, backgroundColor: colors.glassBorder },
  dotOn: { backgroundColor: colors.gold },
  donePill: { flexDirection: 'row-reverse', alignItems: 'center', gap: 4 },
  doneTxt: { color: colors.primary, fontSize: 12 },
}));
