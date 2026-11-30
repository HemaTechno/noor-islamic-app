import React, { useState } from 'react';
import { View, Text, ScrollView, TouchableOpacity, StyleSheet } from 'react-native';
import * as Haptics from 'expo-haptics';
import { azkar, Category } from '../data/azkar';
import { Screen, Glass } from '../components/Glass';
import { colors, lazyStyles } from '../theme';
import { Icon, IconName, hasIcon } from '../components/Icon';

const ICON: Record<string, IconName> = { morning: 'sunrise', evening: 'sunset', 'after-prayer': 'mosque', sleep: 'moon', wake: 'clock', salawat: 'sparkles', istighfar: 'heart', food: 'utensils', home: 'star', mosque: 'cube', travel: 'location', distress: 'leaf' };

export default function AzkarScreen() {
  const [cat, setCat] = useState<Category | null>(null);
  const [counts, setCounts] = useState<Record<string, number>>({});

  if (!cat) {
    return (
      <Screen>
        <ScrollView contentContainerStyle={s.container}>
          <Text style={s.title}>الأذكار</Text>
          <View style={s.grid}>
            {azkar.map((c) => (
              <Glass key={c.id} style={s.tile} onPress={() => { setCat(c); setCounts({}); }}>
                <View style={{ alignItems: 'center' }}><Icon name={ICON[c.id] || 'heart'} size={34} color={colors.gold} /></View>
                <Text style={s.tileText}>{c.title}</Text>
                <Text style={s.tileSub}>{c.items.length} ذكر</Text>
              </Glass>
            ))}
          </View>
        </ScrollView>
      </Screen>
    );
  }
  return (
    <Screen>
      <ScrollView contentContainerStyle={[s.container, { paddingBottom: 50 }]}>
        <TouchableOpacity onPress={() => setCat(null)}><Text style={s.back}>رجوع ›</Text></TouchableOpacity>
        <Text style={s.title}>{cat.title}</Text>
        {cat.items.map((d, i) => {
          const key = `${cat.id}-${i}`;
          const left = d.count - (counts[key] || 0);
          return (
            <Glass key={key} style={[{ marginBottom: 12 }, left <= 0 && { opacity: 0.45 }]} disabled={left <= 0}
              onPress={() => { Haptics.selectionAsync(); setCounts({ ...counts, [key]: (counts[key] || 0) + 1 }); }}>
              <Text style={s.text}>{d.text}</Text>
              <Text style={s.count}>{left > 0 ? `المتبقي: ${left}` : 'تم'}</Text>
            </Glass>
          );
        })}
      </ScrollView>
    </Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { padding: 16, paddingTop: 56, paddingBottom: 130 },
  title: { color: colors.gold, fontSize: 30, textAlign: 'center', marginBottom: 14, fontWeight: '700' },
  back: { color: colors.gold, fontSize: 16 },
  grid: { flexDirection: 'row-reverse', flexWrap: 'wrap', justifyContent: 'space-between' },
  tile: { width: '48%', marginBottom: 12, paddingVertical: 20, alignItems: 'center' },
  tileText: { color: colors.text, fontSize: 17, textAlign: 'center', marginTop: 8 },
  tileSub: { color: colors.muted, fontSize: 12, marginTop: 2 },
  catText: { color: colors.text, fontSize: 22, textAlign: 'right' },
  text: { color: colors.text, fontSize: 22, lineHeight: 40, textAlign: 'right' },
  count: { color: colors.gold, marginTop: 8, textAlign: 'center' },
}));
