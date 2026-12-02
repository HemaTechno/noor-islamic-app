import { useRail } from '../components/ui';
import React, { useEffect, useMemo, useRef, useState } from 'react';
import { View, Text, FlatList, ScrollView, StyleSheet, TouchableOpacity, Modal, PanResponder } from 'react-native';
import { Icon } from '../components/Icon';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Font from 'expo-font';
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

function Page({ page, size }: { page: number; size: number }) {
  const items = PAGES[page] || [];
  const juz = items[0]?.s.juz?.[items[0].a];
  const blocks: { header?: Surah; text: string }[] = [];
  let cur = '';
  for (const it of items) {
    if (it.a === 0) {
      if (cur) { blocks.push({ text: cur }); cur = ''; }
      blocks.push({ header: it.s, text: '' });
    }
    cur += `${it.s.ayahs[it.a].replace('\ufeff', '')} \uFD3F${toAr(it.a + 1)}\uFD3E `;
  }
  if (cur) blocks.push({ text: cur });
  return (
    <View style={{ flex: 1 }}>
      <View style={s.pageHead}>
        <Text style={s.headTxt}>{items[0] ? items[0].s.name.replace('سُورَةُ ', '') : ''}</Text>
        <Text style={s.headTxt}>{juz ? `الجزء ${toAr(juz)}` : ''}</Text>
      </View>
      <ScrollView key={page} contentContainerStyle={s.pageBody} showsVerticalScrollIndicator={false}>
        {blocks.map((b, i) => b.header ? (
          <View key={i} style={s.surahBanner}>
            <Text style={[s.surahName, fontReady && { fontFamily: FONT }]}>{b.header.name}</Text>
            {b.header.n !== 1 && b.header.n !== 9 && <Text style={[s.basmala, fontReady && { fontFamily: FONT }]}>{BASMALA}</Text>}
          </View>
        ) : (
          <Text key={i} style={[s.ayahs, { fontSize: size, lineHeight: Math.round(size * 1.95) }, fontReady && { fontFamily: FONT }]}>{b.text}</Text>
        ))}
        <Text style={s.pageNo}>{toAr(page)}</Text>
      </ScrollView>
    </View>
  );
}

export default function MushafView({ initialPage }: { initialPage?: number; onPickSurahList?: () => void }) {
  const rail = useRail();
  const [ready, setReady] = useState(false);
  const [page, setPage] = useState(initialPage || 1);
  const [size, setSize] = useState(26);
  const [idx, setIdx] = useState(false);
  const pageRef = useRef(page); pageRef.current = page;

  useEffect(() => {
    (async () => {
      try { await Font.loadAsync({ [FONT]: require('../../assets/fonts/AmiriQuran.ttf') }); fontReady = true; } catch {}
      const saved = await AsyncStorage.getItem('mushaf-page');
      const sz = await AsyncStorage.getItem('mushaf-size');
      if (!initialPage && saved) setPage(Number(saved) || 1);
      if (sz) setSize(Number(sz) || 26);
      setReady(true);
    })();
  }, []);

  const go = (p: number) => {
    const n = Math.min(604, Math.max(1, p));
    setPage(n);
    AsyncStorage.setItem('mushaf-page', String(n));
  };
  const goRef = useRef(go); goRef.current = go;
  const resize = (d: number) => { const n = Math.min(40, Math.max(18, size + d)); setSize(n); AsyncStorage.setItem('mushaf-size', String(n)); };

  // swipe like turning a book: right = next page (Arabic order), left = previous
  const pan = useRef(PanResponder.create({
    onMoveShouldSetPanResponder: (_e, g) => Math.abs(g.dx) > 24 && Math.abs(g.dx) > Math.abs(g.dy) * 1.6,
    onPanResponderRelease: (_e, g) => {
      if (g.dx > 60) goRef.current(pageRef.current + 1);
      else if (g.dx < -60) goRef.current(pageRef.current - 1);
    },
  })).current;

  if (!ready) return <View style={{ flex: 1 }} />;
  return (
    <View style={{ flex: 1, paddingTop: 44, ...rail.both, backgroundColor: colors.light ? '#FBF8EE' : '#0A0E1E' }} {...pan.panHandlers}>
      <Page page={page} size={size} />
      <View style={s.bottom}>
        <TouchableOpacity onPress={() => setIdx(true)} style={s.btn}><Icon name="menu" size={18} /></TouchableOpacity>
        <TouchableOpacity onPress={() => resize(2)} style={s.btn}><Icon name="plus" size={18} /></TouchableOpacity>
        <TouchableOpacity onPress={() => resize(-2)} style={s.btn}><Icon name="minus" size={18} /></TouchableOpacity>
        <View style={{ flex: 1 }} />
        <TouchableOpacity onPress={() => go(page - 1)} style={s.btn}><Icon name="chevR" size={18} /></TouchableOpacity>
        <Text style={s.btnTxt}>{toAr(page)} / ٦٠٤</Text>
        <TouchableOpacity onPress={() => go(page + 1)} style={s.btn}><Icon name="chevL" size={18} /></TouchableOpacity>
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
    </View>
  );
}

const s = lazyStyles(() => {
  const ink = colors.light ? '#1B1A14' : '#EFE9D6';
  return StyleSheet.create({
    pageHead: { flexDirection: 'row-reverse', justifyContent: 'space-between', paddingHorizontal: 22, paddingBottom: 6 },
    headTxt: { color: colors.gold, fontSize: 15 },
    pageBody: { paddingHorizontal: 18, paddingBottom: 160 },
    ayahs: { color: ink, textAlign: 'right', writingDirection: 'rtl' },
    surahBanner: { alignItems: 'center', marginVertical: 10, paddingVertical: 8, borderRadius: 12, borderWidth: 1, borderColor: colors.gold + '99', backgroundColor: colors.gold + '18' },
    surahName: { color: colors.gold, fontSize: 24 },
    basmala: { color: ink, fontSize: 21, marginTop: 6 },
    pageNo: { textAlign: 'center', color: colors.muted, fontSize: 14, marginTop: 16 },
    bottom: { position: 'absolute', bottom: 96, left: 14, right: 14, flexDirection: 'row-reverse', alignItems: 'center', gap: 8 },
    btn: { paddingHorizontal: 14, paddingVertical: 9, borderRadius: 20, backgroundColor: 'rgba(22,27,60,0.85)', borderWidth: 1, borderColor: colors.glassBorder },
    btnTxt: { color: colors.text, fontSize: 15 },
    modalWrap: { flex: 1, backgroundColor: 'rgba(0,0,0,0.6)', justifyContent: 'flex-end' },
    modal: { maxHeight: '80%', backgroundColor: colors.bgMid, borderTopLeftRadius: 24, borderTopRightRadius: 24, padding: 16 },
    modalTitle: { color: colors.text, fontSize: 20, textAlign: 'center', marginBottom: 8 },
    modalRow: { flexDirection: 'row-reverse', justifyContent: 'space-between', paddingVertical: 12, borderBottomWidth: 1, borderBottomColor: 'rgba(128,128,128,0.2)' },
    modalName: { color: colors.text, fontSize: 18 },
    modalPage: { color: colors.muted, fontSize: 15 },
  });
});
