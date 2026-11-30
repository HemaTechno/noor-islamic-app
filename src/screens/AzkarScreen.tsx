import React, { useState } from 'react';
import { View, Text, ScrollView, TouchableOpacity, StyleSheet, useWindowDimensions } from 'react-native';
import * as Haptics from 'expo-haptics';
import { azkar, Category } from '../data/azkar';
import { Screen, Glass } from '../components/Glass';
import { Title } from '../components/ui';
import { colors, lazyStyles } from '../theme';
import { Icon, IconName, hasIcon } from '../components/Icon';

const ICON: Record<string, IconName> = { morning: 'sunrise', evening: 'sunset', 'after-prayer': 'mosque', sleep: 'moon', wake: 'clock', salawat: 'sparkles', istighfar: 'heart', food: 'utensils', home: 'star', mosque: 'cube', travel: 'location', distress: 'leaf' };

export default function AzkarScreen() {
  const [cat, setCat] = useState<Category | null>(null);
  const { width } = useWindowDimensions();
  const tileW = Math.max(130, Math.floor((width - 32 - 12) / 2));
  const [counts, setCounts] = useState<Record<string, number>>({});

  if (!cat) {
    return (
      <Screen>
        <ScrollView contentContainerStyle={s.container}>
          <Title icon="heart">الأذكار</Title>
          <View style={s.grid}>
            {azkar.map((c) => (
              <View key={c.id} style={{ width: tileW, marginBottom: 12 }}>
                <Glass style={s.tile} onPress={() => { setCat(c); setCounts({}); }}>
                  <Icon name={ICON[c.id] || 'heart'} size={30} color={colors.gold} />
                  <Text style={s.tileText} numberOfLines={2} maxFontSizeMultiplier={1.15}>{c.title}</Text>
                  <Text style={s.tileSub} numberOfLines={1} maxFontSizeMultiplier={1.15}>{c.items.length} ذكر</Text>
                </Glass>
              </View>
            ))}
          </View>
        </ScrollView>
      </Screen>
    );
  }
  return (
    <Screen>
      <ScrollView contentContainerStyle={[s.container, { paddingBottom: 150 }]}>
        <TouchableOpacity onPress={() => setCat(null)} style={s.backRow}>
          <Icon name="chevR" size={18} color={colors.gold} />
          <Text style={s.back}>رجوع</Text>
        </TouchableOpacity>
        <View style={s.catHead}>
          <Icon name={ICON[cat.id] || 'heart'} size={26} color={colors.gold} />
          <Text style={[s.title, { marginBottom: 0 }]}>{cat.title}</Text>
        </View>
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
  container: { padding: 16, paddingTop: 56, paddingBottom: 150 },
  title: { color: colors.gold, fontSize: 28, textAlign: 'center', marginBottom: 14, fontWeight: '700' },
  back: { color: colors.gold, fontSize: 16 },
  backRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 4, alignSelf: 'flex-end', marginBottom: 6 },
  catHead: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'center', gap: 10, marginBottom: 14 },
  grid: { flexDirection: 'row-reverse', flexWrap: 'wrap', justifyContent: 'space-between' },
  tile: { minHeight: 132, paddingVertical: 16, paddingHorizontal: 10, alignItems: 'center', justifyContent: 'center' },
  tileText: { color: colors.text, fontSize: 17, textAlign: 'center', marginTop: 8 },
  tileSub: { color: colors.muted, fontSize: 12, marginTop: 2 },
  catText: { color: colors.text, fontSize: 22, textAlign: 'right' },
  text: { color: colors.text, fontSize: 22, lineHeight: 40, textAlign: 'right' },
  count: { color: colors.gold, marginTop: 8, textAlign: 'center' },
}));
