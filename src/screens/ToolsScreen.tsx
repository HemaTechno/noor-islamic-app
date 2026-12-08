import React, { useState } from 'react';
import { View } from 'react-native';
import { Screen } from '../components/Glass';
import { Sidebar, useRail } from '../components/ui';
import QiblaScreen from './QiblaScreen';
import TasbihScreen from './TasbihScreen';
import SalawatScreen from './SalawatScreen';
import DhikrAudioScreen from './DhikrAudioScreen';
import HadithScreen from './HadithScreen';

export default function ToolsScreen() {
  const rail = useRail();
  const [tab, setTab] = useState('hadith');
  return (
    <View style={{ flex: 1 }}>
      <Sidebar top={50} items={[{ id: 'hadith', label: 'الحديث', icon: 'book' }, { id: 'qibla', label: 'القبلة', icon: 'qibla' }, { id: 'tasbih', label: 'السبحة', icon: 'tasbih' }, { id: 'salawat', label: 'الصلاة ﷺ', icon: 'sparkles' }, { id: 'audio', label: 'ذكر صوتي', icon: 'volume' }]} value={tab} onChange={setTab} />
      <View style={{ flex: 1, ...rail.pad() }}>
        {tab === 'hadith' && <HadithScreen />}
        {tab === 'qibla' && <QiblaScreen />}
        {tab === 'tasbih' && <TasbihScreen />}
        {tab === 'salawat' && <SalawatScreen />}
        {tab === 'audio' && <Screen><DhikrAudioScreen /></Screen>}
      </View>
    </View>
  );
}
