import React, { useState } from 'react';
import { View, Text, ScrollView, TouchableOpacity, StyleSheet } from 'react-native';
import * as Haptics from 'expo-haptics';
import { azkar, Category } from '../data/azkar';
import { colors } from '../theme';

export default function AzkarScreen() {
  const [cat, setCat] = useState<Category | null>(null);
  const [counts, setCounts] = useState<Record<string, number>>({});

  if (!cat) {
    return (
      <View style={s.container}>
        <Text style={s.title}>الأذكار</Text>
        {azkar.map((c) => (
          <TouchableOpacity key={c.id} style={s.cat} onPress={() => { setCat(c); setCounts({}); }}>
            <Text style={s.catText}>{c.title}</Text>
          </TouchableOpacity>
        ))}
      </View>
    );
  }
  return (
    <ScrollView style={s.container} contentContainerStyle={{ paddingBottom: 40 }}>
      <TouchableOpacity onPress={() => setCat(null)}><Text style={s.back}>رجوع ›</Text></TouchableOpacity>
      <Text style={s.title}>{cat.title}</Text>
      {cat.items.map((d, i) => {
        const key = `${cat.id}-${i}`;
        const left = d.count - (counts[key] || 0);
        return (
          <TouchableOpacity key={key} style={[s.card, left <= 0 && { opacity: 0.4 }]} disabled={left <= 0}
            onPress={() => { Haptics.selectionAsync(); setCounts({ ...counts, [key]: (counts[key] || 0) + 1 }); }}>
            <Text style={s.text}>{d.text}</Text>
            <Text style={s.count}>{left > 0 ? `المتبقي: ${left}` : 'تم ✓'}</Text>
          </TouchableOpacity>
        );
      })}
    </ScrollView>
  );
}

const s = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.bg, padding: 16, paddingTop: 60 },
  title: { color: colors.gold, fontSize: 28, textAlign: 'center', marginBottom: 12 },
  back: { color: colors.gold, fontSize: 16 },
  cat: { backgroundColor: colors.card, padding: 20, borderRadius: 14, marginBottom: 10 },
  catText: { color: colors.text, fontSize: 20, textAlign: 'right' },
  card: { backgroundColor: colors.card, padding: 16, borderRadius: 14, marginBottom: 10 },
  text: { color: colors.text, fontSize: 22, lineHeight: 38, textAlign: 'right' },
  count: { color: colors.gold, marginTop: 8, textAlign: 'center' },
});
