import React from 'react';
import { View, Text, StyleSheet } from 'react-native';

import { Glass } from './Glass';
import { Icon } from './Icon';
import { colors, lazyStyles } from '../theme';

type H = { t: string; b: string; n: number; k: string; r: string };

const DAILY: H[] = require('../data/daily-hadith.json');

const BOOK: Record<string, string> = { bukhari: 'البخاري', muslim: 'مسلم' };

// The same hadith for the whole day, for everyone, then the next one tomorrow.
const pick = (): H => {
  const days = Math.floor(Date.now() / 86400000);
  const list = DAILY;
  return list[days % list.length];
};

export default function DailyHadith() {
  const h = pick();
  return (
    <Glass style={s.card}>
      <View style={s.head}>
        <Icon name="sparkles" size={16} color={colors.gold} />
        <Text style={s.title}>حديث اليوم</Text>
      </View>
      <Text style={s.text}>{h.t}</Text>
      <Text style={s.src}>
        رواه {BOOK[h.b] || h.b} · {h.n}
        {h.r ? ` · عن ${h.r}` : ''}
      </Text>
    </Glass>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  card: { padding: 16, marginBottom: 12 },
  head: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6, marginBottom: 10 },
  title: { color: colors.gold, fontSize: 14, fontWeight: '700' },
  text: { color: colors.text, fontSize: 17, lineHeight: 32, textAlign: 'right' },
  src: { color: colors.muted, fontSize: 11, textAlign: 'right', marginTop: 10 },
}));
