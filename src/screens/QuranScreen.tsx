import React, { useEffect, useState } from 'react';
import { View, Text, FlatList, TouchableOpacity, StyleSheet } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Screen, Glass } from '../components/Glass';
import { colors, lazyStyles } from '../theme';
import { Segmented, Title } from '../components/ui';
import MushafView from './MushafView';
import QuranAudioScreen from './QuranAudioScreen';
import { Icon } from '../components/Icon';

type Surah = { n: number; name: string; en: string; ayahs: string[]; pages?: number[] };
// bundled at build time (scripts/fetch-quran.mjs), so no internet is needed
const QURAN: Surah[] = require('../data/quran.json');
const BASMALA = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';
const toAr = (n: number) => n.toLocaleString('ar-EG');

function SurahList() {
  const [open, setOpen] = useState<Surah | null>(null);
  const [mark, setMark] = useState<{ n: number; a: number } | null>(null);

  useEffect(() => {
    AsyncStorage.getItem('quran-mark').then((v) => v && setMark(JSON.parse(v)));
  }, []);

  const save = (n: number, a: number) => {
    const m = { n, a };
    setMark(m);
    AsyncStorage.setItem('quran-mark', JSON.stringify(m));
  };

  if (open) {
    return (
      <Screen>
        <View style={s.container}>
          <TouchableOpacity onPress={() => setOpen(null)} style={s.backRow}>
            <Icon name="chevR" size={18} color={colors.gold} />
            <Text style={s.back}>رجوع</Text>
          </TouchableOpacity>
          <Text style={s.title}>{open.name}</Text>
          <FlatList
            data={open.ayahs}
            keyExtractor={(_, i) => String(i)}
            ListHeaderComponent={<Text style={s.basmala}>{open.n !== 1 && open.n !== 9 ? BASMALA : " "}</Text>}
            contentContainerStyle={{ paddingBottom: 150 }}
            renderItem={({ item, index }) => {
              const marked = mark?.n === open.n && mark.a === index;
              return (
                <TouchableOpacity onLongPress={() => save(open.n, index)} activeOpacity={0.8}>
                  <Text style={[s.ayah, marked && s.marked]}>
                    {item} ﴿{toAr(index + 1)}﴾
                  </Text>
                </TouchableOpacity>
              );
            }}
          />
          <Text style={s.hint}>اضغط مطولًا على آية لحفظ علامة القراءة</Text>
        </View>
      </Screen>
    );
  }
  return (
    <Screen>
      <View style={s.container}>
        <Title icon="book">القرآن الكريم</Title>
        {mark && (
          <Glass strong style={{ marginBottom: 10 }} onPress={() => setOpen(QURAN[mark.n - 1])}>
            <Text style={s.cont}>متابعة القراءة: {QURAN[mark.n - 1].name} آية {toAr(mark.a + 1)}</Text>
          </Glass>
        )}
        <FlatList
          data={QURAN}
          keyExtractor={(x) => String(x.n)}
          contentContainerStyle={{ paddingBottom: 150 }}
          renderItem={({ item }) => (
            <Glass style={s.row} onPress={() => setOpen(item)}>
              <View style={s.badge}><Text style={s.badgeTxt} maxFontSizeMultiplier={1.1}>{toAr(item.n)}</Text></View>
              <Text style={s.name} numberOfLines={1} maxFontSizeMultiplier={1.15}>{item.name}</Text>
              <Text style={s.count} maxFontSizeMultiplier={1.1}>{toAr(item.ayahs.length)} آية</Text>
              <Icon name="chevL" size={16} color={colors.muted} />
            </Glass>
          )}
        />
      </View>
    </Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { flex: 1, padding: 16, paddingTop: 0 },
  title: { color: colors.gold, fontSize: 30, textAlign: 'center', marginBottom: 14, fontWeight: '700' },
  back: { color: colors.gold, fontSize: 16, marginBottom: 4 },
  backRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 4, alignSelf: 'flex-end', marginBottom: 2 },
  row: { flexDirection: 'row-reverse', alignItems: 'center', marginBottom: 8, paddingVertical: 12, paddingHorizontal: 14, gap: 12 },
  badge: { width: 38, height: 38, borderRadius: 13, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  badgeTxt: { color: colors.gold, fontSize: 14, fontWeight: '600', fontVariant: ['tabular-nums'] },
  name: { color: colors.text, fontSize: 19, flex: 1, textAlign: 'right' },
  count: { color: colors.muted, fontSize: 12.5 },
  cont: { color: colors.text, textAlign: 'center', fontSize: 17 },
  basmala: { color: colors.gold, fontSize: 26, textAlign: 'center', marginVertical: 14 },
  ayah: { color: colors.text, fontSize: 27, lineHeight: 54, textAlign: 'right', marginBottom: 6 },
  marked: { color: colors.gold },
  hint: { color: colors.muted, textAlign: 'center', fontSize: 12, paddingVertical: 6 },
}));

export default function QuranScreen() {
  const [mode, setMode] = useState('mushaf');
  const [jump, setJump] = useState<number | undefined>(undefined);
  return (
    <View style={{ flex: 1 }}>
      <View style={{ position: 'absolute', top: 0, left: 0, right: 0, zIndex: 5, paddingTop: 44, paddingHorizontal: 20 }} pointerEvents="box-none">
        <Segmented items={[{ id: 'mushaf', label: 'المصحف', icon: 'book' }, { id: 'list', label: 'السور', icon: 'list' }, { id: 'audio', label: 'تلاوة', icon: 'volume' }]} value={mode} onChange={setMode} />
      </View>
      {mode === 'mushaf' ? (
        <MushafView initialPage={jump} onPickSurahList={() => setMode('list')} />
      ) : mode === 'list' ? (
        <View style={{ flex: 1, paddingTop: 104 }}><SurahList /></View>
      ) : (
        <View style={{ flex: 1, paddingTop: 104 }}><QuranAudioScreen /></View>
      )}
    </View>
  );
}
