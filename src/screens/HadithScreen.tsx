import React, { useMemo, useState } from 'react';
import { View, Text, TextInput, FlatList, TouchableOpacity, StyleSheet, ActivityIndicator } from 'react-native';
import { Screen, Glass } from '../components/Glass';
import { Title, useTopPad } from '../components/ui';
import { colors, lazyStyles } from '../theme';
import { Icon } from '../components/Icon';

// The six books are bundled as separate JSON modules, so a book is only parsed the
// first time it is opened and the app still starts instantly with no network.
type H = { n: number; k: string; b: string; t: string; r: string };

const BOOKS: { key: string; title: string; short: string; load: () => H[] }[] = [
  { key: 'bukhari', title: 'صحيح البخاري', short: 'البخاري', load: () => require('../../assets/hadith/bukhari.json') },
  { key: 'muslim', title: 'صحيح مسلم', short: 'مسلم', load: () => require('../../assets/hadith/muslim.json') },
  { key: 'abudawud', title: 'سنن أبي داود', short: 'أبو داود', load: () => require('../../assets/hadith/abudawud.json') },
  { key: 'tirmidhi', title: 'سنن الترمذي', short: 'الترمذي', load: () => require('../../assets/hadith/tirmidhi.json') },
  { key: 'nasai', title: 'سنن النسائي', short: 'النسائي', load: () => require('../../assets/hadith/nasai.json') },
  { key: 'ibnmajah', title: 'سنن ابن ماجه', short: 'ابن ماجه', load: () => require('../../assets/hadith/ibnmajah.json') },
];

const AR = (s: string) =>
  s
    .replace(/[\u064B-\u0652\u0670\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/[ؤئ]/g, 'ء');

export default function HadithScreen() {
  const topPad = useTopPad();
  const [book, setBook] = useState<(typeof BOOKS)[number] | null>(null);
  const [kitab, setKitab] = useState<string | null>(null);
  const [q, setQ] = useState('');
  const [rows, setRows] = useState<H[] | null>(null);

  const open = (b: (typeof BOOKS)[number]) => {
    setBook(b);
    setRows(null);
    setQ('');
    // let the tap paint before the JSON parse
    setTimeout(() => {
      try {
        setRows(b.load() as H[]);
      } catch {
        setRows([]);
      }
    }, 30);
  };

  const chapters = useMemo(() => {
    if (!rows) return [];
    const map = new Map<string, number>();
    for (const r of rows) map.set(r.k || 'غير مصنّف', (map.get(r.k || 'غير مصنّف') || 0) + 1);
    return [...map.entries()].map(([title, count]) => ({ title, count }));
  }, [rows]);

  const shown = useMemo(() => {
    if (!rows) return [];
    let list = kitab ? rows.filter((r) => (r.k || 'غير مصنّف') === kitab) : rows;
    const s = q.trim();
    if (s) {
      const needle = AR(s);
      list = list.filter((r) => AR(r.t).includes(needle) || AR(r.r).includes(needle) || String(r.n).includes(s));
    }
    return list;
  }, [rows, kitab, q]);

  // ── book list ──────────────────────────────────────────────────────────────
  if (!book) {
    return (
      <Screen>
        <FlatList
          data={BOOKS}
          keyExtractor={(b) => b.key}
          contentContainerStyle={[s.container, { paddingTop: topPad }]}
          ListHeaderComponent={
            <View>
              <Title icon="book">الحديث</Title>
              <Text style={s.sub}>ستة كتب، ٣٤ ألف حديث، كلها على الجهاز بدون إنترنت</Text>
            </View>
          }
          renderItem={({ item }) => (
            <Glass style={s.bookCard} onPress={() => open(item)}>
              <View style={s.bookRow}>
                <Icon name="book" size={22} color={colors.gold} />
                <Text style={s.bookTitle}>{item.title}</Text>
                <Icon name="chevR" size={16} color={colors.muted} />
              </View>
            </Glass>
          )}
          ListFooterComponent={<Text style={s.footer}>المصدر: مشروع open-hadith-data (رخصة CC BY 4.0)، والمتون ملك عام</Text>}
        />
      </Screen>
    );
  }

  // ── chapters ───────────────────────────────────────────────────────────────
  if (rows && !kitab && !q) {
    return (
      <Screen>
        <FlatList
          data={chapters}
          keyExtractor={(c) => c.title}
          contentContainerStyle={[s.container, { paddingTop: topPad }]}
          ListHeaderComponent={
            <View>
              <TouchableOpacity style={s.backRow} onPress={() => { setBook(null); setRows(null); }}>
                <Icon name="chevR" size={18} color={colors.gold} />
                <Text style={s.back}>الكتب</Text>
              </TouchableOpacity>
              <Text style={s.h1}>{book.title}</Text>
              <Text style={s.sub}>{chapters.length} كتاب · {rows.length} حديث</Text>
              <SearchBox value={q} onChange={setQ} placeholder="ابحث في الكتاب كله" />
            </View>
          }
          renderItem={({ item }) => (
            <Glass style={s.kitabCard} onPress={() => setKitab(item.title)}>
              <View style={s.bookRow}>
                <Text style={s.kitabTitle}>{item.title}</Text>
                <Text style={s.count}>{item.count}</Text>
              </View>
            </Glass>
          )}
        />
      </Screen>
    );
  }

  // ── hadiths ────────────────────────────────────────────────────────────────
  return (
    <Screen>
      <FlatList
        data={shown}
        keyExtractor={(h, i) => `${h.n}-${i}`}
        contentContainerStyle={[s.container, { paddingTop: topPad, paddingBottom: 130 }]}
        initialNumToRender={8}
        windowSize={7}
        ListHeaderComponent={
          <View>
            <TouchableOpacity style={s.backRow} onPress={() => { setKitab(null); setQ(''); }}>
              <Icon name="chevR" size={18} color={colors.gold} />
              <Text style={s.back}>{book.short}</Text>
            </TouchableOpacity>
            <Text style={s.h1} numberOfLines={2}>{kitab || book.title}</Text>
            <SearchBox value={q} onChange={setQ} placeholder="ابحث في الكتاب كله" />
            {q.trim().length > 0 && (
              <Text style={s.sub}>{shown.length} نتيجة في {book.short}</Text>
            )}
          </View>
        }
        renderItem={({ item }) => (
          <Glass style={s.hadithCard}>
            <Text style={s.hadithText}>{item.t}</Text>
            <View style={s.meta}>
              <Text style={s.metaTxt}>
                {book.short} · {item.n}
                {item.r ? ` · عن ${item.r}` : ''}
              </Text>
            </View>
          </Glass>
        )}
        ListEmptyComponent={
          rows ? (
            <View style={s.empty}>
              <Icon name="book" size={28} color={colors.muted} />
              <Text style={s.emptyTxt}>{q ? 'مفيش نتيجة بالبحث ده' : 'مفيش أحاديث'}</Text>
            </View>
          ) : (
            <ActivityIndicator color={colors.gold} style={{ marginTop: 30 }} />
          )
        }
      />
    </Screen>
  );
}

function SearchBox({ value, onChange, placeholder }: { value: string; onChange: (v: string) => void; placeholder: string }) {
  return (
    <View style={s.searchWrap}>
      <Icon name="menu" size={16} color={colors.muted} />
      <TextInput
        value={value}
        onChangeText={onChange}
        placeholder={placeholder}
        placeholderTextColor={colors.muted}
        style={s.search}
        textAlign="right"
        returnKeyType="search"
      />
      {value.length > 0 && (
        <TouchableOpacity onPress={() => onChange('')} hitSlop={10}>
          <Icon name="close" size={16} color={colors.muted} />
        </TouchableOpacity>
      )}
    </View>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { padding: 16, paddingBottom: 140 },
  sub: { color: colors.muted, fontSize: 13, textAlign: 'center', marginTop: 6, marginBottom: 14 },
  h1: { color: colors.text, fontSize: 21, textAlign: 'center', fontWeight: '700', marginBottom: 4 },
  footer: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 18, opacity: 0.7 },
  bookCard: { marginBottom: 10, paddingVertical: 16, paddingHorizontal: 14 },
  bookRow: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', gap: 10 },
  bookTitle: { color: colors.text, fontSize: 18, flex: 1, textAlign: 'right' },
  kitabCard: { marginBottom: 8, paddingVertical: 13, paddingHorizontal: 14 },
  kitabTitle: { color: colors.text, fontSize: 15, flex: 1, textAlign: 'right' },
  count: { color: colors.gold, fontSize: 12 },
  backRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 4, alignSelf: 'flex-end', marginBottom: 10 },
  back: { color: colors.gold, fontSize: 15 },
  searchWrap: {
    flexDirection: 'row-reverse', alignItems: 'center', gap: 8, marginBottom: 14,
    backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder,
    borderRadius: 14, paddingHorizontal: 12, height: 44,
  },
  search: { flex: 1, color: colors.text, fontSize: 14, padding: 0 },
  hadithCard: { marginBottom: 12, paddingVertical: 14, paddingHorizontal: 14 },
  hadithText: { color: colors.text, fontSize: 17, lineHeight: 32, textAlign: 'right' },
  meta: { marginTop: 10, borderTopWidth: 1, borderTopColor: colors.glassBorder, paddingTop: 8 },
  metaTxt: { color: colors.muted, fontSize: 11, textAlign: 'right' },
  empty: { alignItems: 'center', marginTop: 40, gap: 10 },
  emptyTxt: { color: colors.muted, fontSize: 14 },
}));
