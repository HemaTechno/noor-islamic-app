import React, { useEffect, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Haptics from 'expo-haptics';
import { colors } from '../theme';

const PHRASES = ['سبحان الله', 'الحمد لله', 'الله أكبر', 'لا إله إلا الله', 'أستغفر الله'];

export default function TasbihScreen() {
  const [count, setCount] = useState(0);
  const [idx, setIdx] = useState(0);
  const [total, setTotal] = useState(0);

  useEffect(() => {
    AsyncStorage.getItem('tasbih-total').then((v) => v && setTotal(Number(v)));
  }, []);

  const tap = () => {
    const n = count + 1;
    setCount(n);
    const t = total + 1;
    setTotal(t);
    AsyncStorage.setItem('tasbih-total', String(t));
    Haptics.impactAsync(n % 33 === 0 ? Haptics.ImpactFeedbackStyle.Heavy : Haptics.ImpactFeedbackStyle.Light);
  };

  return (
    <View style={s.container}>
      <Text style={s.title}>السبحة</Text>
      <TouchableOpacity onPress={() => { setIdx((idx + 1) % PHRASES.length); setCount(0); }}>
        <Text style={s.phrase}>{PHRASES[idx]} ⟳</Text>
      </TouchableOpacity>
      <TouchableOpacity style={s.btn} onPress={tap} activeOpacity={0.8}>
        <Text style={s.count}>{count}</Text>
      </TouchableOpacity>
      <Text style={s.muted}>الإجمالي: {total}</Text>
      <TouchableOpacity onPress={() => setCount(0)}><Text style={s.reset}>تصفير</Text></TouchableOpacity>
    </View>
  );
}

const s = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.bg, alignItems: 'center', paddingTop: 60 },
  title: { color: colors.gold, fontSize: 28 },
  phrase: { color: colors.text, fontSize: 28, marginVertical: 24 },
  btn: { width: 240, height: 240, borderRadius: 120, backgroundColor: colors.primary, justifyContent: 'center', alignItems: 'center' },
  count: { color: '#fff', fontSize: 72 },
  muted: { color: colors.muted, marginTop: 24 },
  reset: { color: colors.gold, marginTop: 16, fontSize: 16 },
});
