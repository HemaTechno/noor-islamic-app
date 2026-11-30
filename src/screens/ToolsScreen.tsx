import React, { useEffect, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Haptics from 'expo-haptics';
import { Screen, Glass } from '../components/Glass';
import { Segmented } from '../components/ui';
import QiblaScreen from './QiblaScreen';
import TasbihScreen from './TasbihScreen';
import DhikrAudioScreen from './DhikrAudioScreen';
import { colors, lazyStyles } from '../theme';

function Salawat() {
  const [n, setN] = useState(0);
  const [total, setTotal] = useState(0);
  useEffect(() => { AsyncStorage.getItem('salawat-total').then((v) => v && setTotal(Number(v))); }, []);
  const tap = () => {
    setN(n + 1); const t = total + 1; setTotal(t);
    AsyncStorage.setItem('salawat-total', String(t));
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
  };
  return (
    <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', padding: 24 }}>
      <Text style={s.phrase}>اللهم صلِّ وسلِّم على نبينا محمد ﷺ</Text>
      <TouchableOpacity activeOpacity={0.8} onPress={tap}>
        <Glass strong style={s.btn}><Text style={s.count}>{n.toLocaleString('ar-EG')}</Text></Glass>
      </TouchableOpacity>
      <Text style={s.sub}>الإجمالي: {total.toLocaleString('ar-EG')}</Text>
      <TouchableOpacity onPress={() => setN(0)}><Text style={[s.sub, { color: colors.gold, marginTop: 12 }]}>تصفير</Text></TouchableOpacity>
    </View>
  );
}

export default function ToolsScreen() {
  const [tab, setTab] = useState('qibla');
  return (
    <View style={{ flex: 1 }}>
      <View style={{ position: 'absolute', top: 0, left: 0, right: 0, zIndex: 5, paddingTop: 44, paddingHorizontal: 20 }}>
        <Segmented items={[{ id: 'qibla', label: 'القبلة', icon: 'qibla' }, { id: 'tasbih', label: 'السبحة', icon: 'tasbih' }, { id: 'salawat', label: 'الصلاة على النبي', icon: 'sparkles' }, { id: 'audio', label: 'ذكر صوتي', icon: 'volume' }]} value={tab} onChange={setTab} />
      </View>
      <View style={{ flex: 1, paddingTop: 104 }}>
        {tab === 'qibla' && <QiblaScreen />}
        {tab === 'tasbih' && <TasbihScreen />}
        {tab === 'salawat' && <Screen><Salawat /></Screen>}
        {tab === 'audio' && <Screen><DhikrAudioScreen /></Screen>}
      </View>
    </View>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  phrase: { color: colors.text, fontSize: 22, textAlign: 'center', marginBottom: 30, lineHeight: 36 },
  btn: { width: 210, height: 210, borderRadius: 105, alignItems: 'center', justifyContent: 'center' },
  count: { color: colors.gold, fontSize: 64, fontWeight: '300' },
  sub: { color: colors.muted, fontSize: 16, marginTop: 20 },
}));
