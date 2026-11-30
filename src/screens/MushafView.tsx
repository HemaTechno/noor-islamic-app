import React, { useEffect, useMemo, useRef, useState } from 'react';
import { View, Text, FlatList, ScrollView, StyleSheet, TouchableOpacity, useWindowDimensions, Modal } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Font from 'expo-font';
import { LinearGradient } from 'expo-linear-gradient';
import { colors, lazyStyles } from '../theme';

type Surah = { n: number; name: string; en: string; ayahs: string[]; pages?: number[]; juz?: number[] };
const QURAN: Surah[] = require('../data/quran.json');
const toAr = (n: number) => n.toLocaleString('ar-EG');
const BASMALA = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

type PageItem = { s: Surah; a: number };
// page number (1..604) -> ayahs on it. Built once from the bundled text (offline).
const PAGES: PageItem[][] = (() => {
  const pages: PageItem[][] = Array.from({ length: 605 }, () => []);
  for (const s of QURAN) s.ayahs.forEach((_, a) => { const p = s.pages?.[a]; if (p) pages[p].push({ s, a }); });
  return pages;
})();
const FIRST_PAGE: Record<number, number> = {};
for (const s of QURAN) FIRST_PAGE[s.n] = s.pages?.[0] || 1;

let fontReady = false;
const FONT = 'AmiriQuran';

function Page({ page, width }: { page: number; width: number }) {
  const items = PAGES[page] || [];
  const juz = items[0]?.s.juz?.[items[0].a];
  const blocks: { header?: Surah; text: string }[] = [];
  let cur = '';
  for (const it of items) {
    if (it.a === 0) {
      if (cur) { blocks.push({ text: cur }); cur = ''; }
      blocks.push({ header: it.s, text: '' });
    }
    cur += `${it.s.ayahs[it.a].replace('\ufeff', '')} \u06DD${toAr(it.a + 1)} `;
  }
  if (cur) blocks.push({ text: cur });
  return (
    <View style={{ width, flex: 1 }}>
      <View style={s.pageHead}>
        <Text style={s.headTxt}>{items[0] ? items[0].s.name.replace('سُورَةُ ', '') : ''}</Text>
        <Text style={s.headTxt}>{juz ? `الجزء ${toAr(juz)}` : ''}</Text>
      </View>
      <ScrollView contentContainerStyle={s.pageBody} showsVerticalScrollIndicator={false}>
        {blocks.map((b, i) => b.header ? (
          <View key={i} style={s.surahBanner}>
            <Text style={s.surahName}>{b.header.name}</Text>
            {b.header.n !== 1 && b.header.n !== 9 && <Text style={s.basmala}>{BASMALA}</Text>}
          </View>
        ) : (
          <Text key={i} style={[s.ayahs, fontReady && { fontFamily: FONT }]}>{b.text}</Text>
        ))}
      </ScrollView>
    </View>
  );
}

export default function MushafView({ initialPage }: { initialPage?: number; onPickSurahList?: () => void }) {
  const { width } = useWindowDimensions();
  const [ready, setReady] = useState(false);
  const [page, setPage] = useState(initialPage || 1);
  const [idx, setIdx] = useState(false);
  const list = useRef<FlatList>(null);
  const data = useMemo(() => Array.from({ length: 604 }, (_, i) => i + 1), []);

  useEffect(() => {
    (async () => {
      try { await Font.loadAsync({ [FONT]: require('../../assets/fonts/AmiriQuran.ttf') }); fontReady = true; } catch {}
      const saved = await AsyncStorage.getItem('mushaf-page');
      if (!initialPage && saved) setPage(Number(saved) || 1);
      setReady(true);
    })();
  }, []);

  const go = (p: number) => {
    setPage(p);
    AsyncStorage.setItem('mushaf-page', String(p));
    list.current?.scrollToIndex({ index: p - 1, animated: false });
  };

  if (!ready) return <View style={{ flex: 1 }} />;
  return (
    <LinearGradient colors={colors.light ? ['#FBF8EE', '#F4EEDC'] : ['#0C1411', '#080D0B']} style={{ flex: 1, paddingTop: 92 }}>
      <FlatList
        ref={list}
        data={data}
        horizontal
        inverted
        pagingEnabled
        initialScrollIndex={page - 1}
        getItemLayout={(_, i) => ({ length: width, offset: width * i, index: i })}
        keyExtractor={(i) => String(i)}
        windowSize={3}
        initialNumToRender={1}
        maxToRenderPerBatch={2}
        showsHorizontalScrollIndicator={false}
        onMomentumScrollEnd={(e) => {
          const p = Math.round(e.nativeEvent.contentOffset.x / width) + 1;
          // inverted horizontal lists report offsets from the right edge, which matches item order
          if (p >= 1 && p <= 604) { setPage(p); AsyncStorage.setItem('mushaf-page', String(p)); }
        }}
        renderItem={({ item }) => <Page page={item} width={width} />}
      />
      <View style={s.bottom}>
        <TouchableOpacity onPress={() => setIdx(true)} style={s.btn}><Text style={s.btnTxt}>☰ فهرس السور</Text></TouchableOpacity>
        <TouchableOpacity onPress={() => go(Math.max(1, page - 1))} style={s.btn}><Text style={s.btnTxt}>›</Text></TouchableOpacity>
        <Text style={s.btnTxt}>{toAr(page)} / ٦٠٤</Text>
        <TouchableOpacity onPress={() => go(Math.min(604, page + 1))} style={s.btn}><Text style={s.btnTxt}>‹</Text></TouchableOpacity>
      </View>
      <Modal visible={idx} animationType="slide" onRequestClose={() => setIdx(false)} transparent>
        <View style={s.modalWrap}>
          <View style={s.modal}>
            <Text style={s.modalTitle}>اختر سورة</Text>
            <FlatList
              data={QURAN}
              keyExtractor={(x) => String(x.n)}
              renderItem={({ item }) => (
                <TouchableOpacity style={s.modalRow} onPress={() => { setIdx(false); go(FIRST_PAGE[item.n]); }}>
                  <Text style={s.modalPage}>{toAr(FIRST_PAGE[item.n])}</Text>
                  <Text style={s.modalName}>{toAr(item.n)}. {item.name.replace('سُورَةُ ', '')}</Text>
                </TouchableOpacity>
              )}
            />
            <TouchableOpacity onPress={() => setIdx(false)} style={[s.btn, { alignSelf: 'center', marginTop: 8 }]}><Text style={s.btnTxt}>إغلاق</Text></TouchableOpacity>
          </View>
        </View>
      </Modal>
    </LinearGradient>
  );
}

const s = lazyStyles(() => {
  const ink = colors.light ? '#1B1A14' : '#EFE9D6';
  return StyleSheet.create({
    pageHead: { flexDirection: 'row-reverse', justifyContent: 'space-between', paddingHorizontal: 22, paddingBottom: 6 },
    headTxt: { color: colors.gold, fontSize: 15 },
    pageBody: { paddingHorizontal: 18, paddingBottom: 160 },
    ayahs: { color: ink, fontSize: 25, lineHeight: 50, textAlign: 'justify', writingDirection: 'rtl' },
    surahBanner: { alignItems: 'center', marginVertical: 10, paddingVertical: 8, borderRadius: 12, borderWidth: 1, borderColor: colors.gold + '99', backgroundColor: colors.gold + '18' },
    surahName: { color: colors.gold, fontSize: 24 },
    basmala: { color: ink, fontSize: 21, marginTop: 6 },
    pageNo: { position: 'absolute', bottom: 70, alignSelf: 'center', color: colors.muted, fontSize: 14 },
    bottom: { position: 'absolute', bottom: 96, left: 14, right: 14, flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between' },
    btn: { paddingHorizontal: 14, paddingVertical: 8, borderRadius: 16, borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
    btnTxt: { color: colors.text, fontSize: 15 },
    modalWrap: { flex: 1, backgroundColor: 'rgba(0,0,0,0.6)', justifyContent: 'flex-end' },
    modal: { maxHeight: '80%', backgroundColor: colors.bgMid, borderTopLeftRadius: 24, borderTopRightRadius: 24, padding: 16 },
    modalTitle: { color: colors.text, fontSize: 20, textAlign: 'center', marginBottom: 8 },
    modalRow: { flexDirection: 'row-reverse', justifyContent: 'space-between', paddingVertical: 12, borderBottomWidth: 1, borderBottomColor: 'rgba(128,128,128,0.2)' },
    modalName: { color: colors.text, fontSize: 18 },
    modalPage: { color: colors.muted, fontSize: 15 },
  });
});
