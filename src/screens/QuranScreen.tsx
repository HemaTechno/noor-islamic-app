import React, { useEffect, useState } from 'react';
import { View, Text, FlatList, TouchableOpacity, StyleSheet, ActivityIndicator } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { colors } from '../theme';

type Surah = { number: number; name: string; englishName: string; numberOfAyahs: number };
type Ayah = { number: number; numberInSurah: number; text: string };

const API = 'https://api.alquran.cloud/v1';

async function cached<T>(key: string, url: string, pick: (j: any) => T): Promise<T> {
  const hit = await AsyncStorage.getItem(key);
  if (hit) return JSON.parse(hit);
  const res = await fetch(url);
  const data = pick(await res.json());
  await AsyncStorage.setItem(key, JSON.stringify(data));
  return data;
}

export default function QuranScreen() {
  const [surahs, setSurahs] = useState<Surah[]>([]);
  const [open, setOpen] = useState<Surah | null>(null);
  const [ayahs, setAyahs] = useState<Ayah[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    cached('surahs', `${API}/surah`, (j) => j.data as Surah[])
      .then(setSurahs).catch(() => setError('تعذر التحميل، تأكد من الاتصال بالإنترنت'))
      .finally(() => setLoading(false));
  }, []);

  const openSurah = async (sr: Surah) => {
    setOpen(sr); setLoading(true); setError('');
    try {
      setAyahs(await cached(`surah-${sr.number}`, `${API}/surah/${sr.number}/quran-uthmani`, (j) => j.data.ayahs as Ayah[]));
    } catch { setError('تعذر التحميل، تأكد من الاتصال بالإنترنت'); }
    setLoading(false);
  };

  if (open) {
    return (
      <View style={s.container}>
        <TouchableOpacity onPress={() => { setOpen(null); setAyahs([]); }}><Text style={s.back}>رجوع ›</Text></TouchableOpacity>
        <Text style={s.title}>{open.name}</Text>
        {loading ? <ActivityIndicator color={colors.gold} /> : (
          <FlatList data={ayahs} keyExtractor={(a) => String(a.number)}
            renderItem={({ item }) => (
              <Text style={s.ayah}>{item.text} ﴿{item.numberInSurah.toLocaleString('ar-EG')}﴾</Text>
            )} />
        )}
        {!!error && <Text style={s.muted}>{error}</Text>}
      </View>
    );
  }
  return (
    <View style={s.container}>
      <Text style={s.title}>القرآن الكريم</Text>
      {loading && <ActivityIndicator color={colors.gold} />}
      {!!error && <Text style={s.muted}>{error}</Text>}
      <FlatList data={surahs} keyExtractor={(x) => String(x.number)}
        renderItem={({ item }) => (
          <TouchableOpacity style={s.row} onPress={() => openSurah(item)}>
            <Text style={s.num}>{item.number}</Text>
            <Text style={s.name}>{item.name}</Text>
            <Text style={s.muted}>{item.numberOfAyahs} آية</Text>
          </TouchableOpacity>
        )} />
    </View>
  );
}

const s = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.bg, padding: 16, paddingTop: 60 },
  title: { color: colors.gold, fontSize: 28, textAlign: 'center', marginBottom: 12 },
  back: { color: colors.gold, fontSize: 16, marginBottom: 4 },
  muted: { color: colors.muted, textAlign: 'center' },
  row: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', backgroundColor: colors.card, padding: 14, borderRadius: 12, marginBottom: 8 },
  num: { color: colors.gold, width: 36, textAlign: 'center' },
  name: { color: colors.text, fontSize: 20, flex: 1, textAlign: 'right', marginHorizontal: 8 },
  ayah: { color: colors.text, fontSize: 26, lineHeight: 52, textAlign: 'right', marginBottom: 8 },
});
