import React, { useEffect, useMemo, useState } from 'react';
import { View, Text, FlatList, TouchableOpacity, StyleSheet } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useAudioPlayer, useAudioPlayerStatus, setAudioModeAsync } from 'expo-audio';
import * as Haptics from 'expo-haptics';
import { Screen, Glass } from '../components/Glass';
import { Icon } from '../components/Icon';
import { colors, lazyStyles } from '../theme';
import { showDialog } from '../components/Dialog';
import {
  RECITERS, surahUrl, fileFor, isDownloaded, downloadedList, downloadSurah, deleteSurah, getReciter, setReciter,
} from '../quranAudio';

type Surah = { n: number; name: string; ayahs: string[] };
const QURAN: Surah[] = require('../data/quran.json');
const toAr = (n: number) => n.toLocaleString('ar-EG');
const fmt = (sec: number) => {
  const t = Math.max(0, Math.floor(sec || 0));
  return `${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}`;
};

function PlayerBar({ uri, title, saved, onClose, onPrev, onNext }: { uri: string; title: string; saved: boolean; onClose: () => void; onPrev: () => void; onNext: () => void }) {
  const player = useAudioPlayer({ uri });
  const st = useAudioPlayerStatus(player);
  const [w, setW] = useState(0);
  const [rep, setRep] = useState(false);
  const ins = useSafeAreaInsets();

  useEffect(() => {
    setAudioModeAsync({ playsInSilentMode: true, shouldPlayInBackground: true, interruptionMode: 'doNotMix' }).catch(() => {});
    try { player.play(); } catch {}
    return () => { try { player.pause(); } catch {} };
  }, []);

  const dur = st?.duration || 0;
  const cur = st?.currentTime || 0;
  const pct = dur > 0 ? Math.min(1, cur / dur) : 0;

  const toggle = () => {
    Haptics.selectionAsync();
    try { st?.playing ? player.pause() : player.play(); } catch {}
  };

  useEffect(() => {
    if (rep && st && st.didJustFinish) { try { player.seekTo(0); player.play(); } catch {} }
  }, [st?.didJustFinish, rep]);

  return (
    <View style={[s.barWrap, { bottom: Math.max(12, ins.bottom + 4) + 70 }]}>
      <Glass strong style={s.bar}>
        <View style={s.barTop}>
          <View style={s.barText}>
            <Text style={s.barTitle} numberOfLines={1} maxFontSizeMultiplier={1.1}>{title}</Text>
            <Text style={s.barSub} maxFontSizeMultiplier={1.05}>{saved ? 'محفوظة على الجهاز · تشتغل بدون نت' : 'بتشتغل من النت'}</Text>
          </View>
          <TouchableOpacity onPress={() => { setRep(!rep); Haptics.selectionAsync(); }} hitSlop={10} style={[s.close, rep && { backgroundColor: colors.gold + '33', borderColor: colors.gold }]}>
            <Icon name="repeat" size={14} color={rep ? colors.gold : colors.muted} />
          </TouchableOpacity>
          <TouchableOpacity onPress={onClose} hitSlop={12} style={s.close}>
            <Icon name="close" size={15} color={colors.muted} />
          </TouchableOpacity>
        </View>
        <View style={s.progressRow}>
          <Text style={s.time} maxFontSizeMultiplier={1} allowFontScaling={false}>{fmt(cur)}</Text>
          <TouchableOpacity
            activeOpacity={1}
            style={s.track}
            onLayout={(e) => setW(e.nativeEvent.layout.width)}
            onPress={(e) => { if (dur > 0 && w > 0) { try { player.seekTo((e.nativeEvent.locationX / w) * dur); } catch {} } }}>
            <View style={s.trackFill}><View style={[s.trackDone, { width: `${pct * 100}%` }]} /></View>
          </TouchableOpacity>
          <Text style={s.time} maxFontSizeMultiplier={1} allowFontScaling={false}>{fmt(dur)}</Text>
        </View>
        <View style={s.controls}>
          <TouchableOpacity onPress={onPrev} hitSlop={12} style={s.skip}>
            <Icon name="chevR" size={20} color={colors.text} />
          </TouchableOpacity>
          <TouchableOpacity onPress={toggle} style={s.playBtn} activeOpacity={0.85}>
            {st?.playing ? (
              <View style={s.pauseIcon}>
                <View style={s.pauseBar} />
                <View style={s.pauseBar} />
              </View>
            ) : (
              <View style={s.playIcon} />
            )}
          </TouchableOpacity>
          <TouchableOpacity onPress={onNext} hitSlop={12} style={s.skip}>
            <Icon name="chevL" size={20} color={colors.text} />
          </TouchableOpacity>
        </View>
      </Glass>
    </View>
  );
}

export default function QuranAudioScreen({ initialSurah }: { initialSurah?: number }) {
  const [reciter, setRec] = useState(RECITERS[0].id);
  const [ready, setReady] = useState(false);
  const [downloaded, setDownloaded] = useState<number[]>([]);
  const [busy, setBusy] = useState<Record<number, number>>({});
  const [track, setTrack] = useState<{ n: number; uri: string } | null>(null);

  useEffect(() => {
    (async () => {
      const r = await getReciter();
      setRec(r);
      setDownloaded(await downloadedList(r));
      setReady(true);
    })();
  }, []);

  useEffect(() => {
    if (!ready) return;
    downloadedList(reciter).then(setDownloaded);
    setTrack(null);
  }, [reciter]);

  useEffect(() => {
    if (ready && initialSurah) play(initialSurah);
  }, [ready, initialSurah]);

  const isDl = (n: number) => downloaded.indexOf(n) >= 0;

  const play = (n: number) => {
    Haptics.selectionAsync();
    setTrack({ n, uri: isDl(n) ? fileFor(reciter, n) : surahUrl(reciter, n) });
  };

  const step = (d: number) => {
    if (!track) return;
    const n = Math.min(114, Math.max(1, track.n + d));
    play(n);
  };

  const save = async (n: number) => {
    Haptics.selectionAsync();
    setBusy((b) => ({ ...b, [n]: 0.01 }));
    try {
      await downloadSurah(reciter, n, (p) => setBusy((b) => ({ ...b, [n]: Math.max(0.01, p) })));
      setDownloaded(await downloadedList(reciter));
    } catch {
      showDialog({ title: 'تعذّر التحميل', body: 'اتأكد من الاتصال بالنت وجرّب تاني.', icon: 'info' });
    } finally {
      setBusy((b) => { const c = { ...b }; delete c[n]; return c; });
    }
  };

  const removeDl = (n: number) => {
    showDialog({
      title: 'تحذف التحميل؟',
      body: 'السورة هتتشال من الجهاز، وتقدر تنزّلها تاني في أي وقت.',
      icon: 'download',
      buttons: [
        { text: 'إلغاء', style: 'ghost' },
        { text: 'احذف', style: 'danger', onPress: () => { deleteSurah(reciter, n).then(() => downloadedList(reciter).then(setDownloaded)); if (track?.n === n && isDl(n)) setTrack(null); } },
      ],
    });
  };

  const nameOf = (n: number) => (QURAN[n - 1] ? QURAN[n - 1].name : '');
  const recName = useMemo(() => (RECITERS.find((r) => r.id === reciter) || RECITERS[0]).name, [reciter]);

  return (
    <Screen>
      <View style={s.container}>
        <Text style={s.hint}>نزّل السورة مرة واحدة، وتشتغل بعد كده من غير نت.</Text>
        <View style={s.chips}>
          {RECITERS.map((r) => {
            const on = r.id === reciter;
            return (
              <TouchableOpacity key={r.id} onPress={() => setRec(r.id)} activeOpacity={0.75}
                style={[s.chip, on && s.chipOn]}>
                <Text style={[s.chipTxt, on && s.chipTxtOn]} numberOfLines={1} allowFontScaling={false}>{r.short}</Text>
              </TouchableOpacity>
            );
          })}
        </View>
        <FlatList
          data={QURAN}
          keyExtractor={(x) => String(x.n)}
          contentContainerStyle={{ paddingBottom: track ? 210 : 150 }}
          renderItem={({ item }) => {
            const p = busy[item.n];
            const dl = isDl(item.n);
            const playing = track?.n === item.n;
            return (
              <Glass style={[s.row, playing && s.rowOn]} onPress={() => play(item.n)}>
                <View style={[s.badge, playing && s.badgeOn]}>
                  <Text style={s.badgeTxt} maxFontSizeMultiplier={1.1}>{toAr(item.n)}</Text>
                </View>
                <TouchableOpacity onLongPress={() => dl && removeDl(item.n)} activeOpacity={0.8} style={{ flex: 1 }}>
                  <Text style={[s.name, playing && { color: colors.gold }]} numberOfLines={1} maxFontSizeMultiplier={1.15}>{item.name}</Text>
                  <Text style={s.sub} maxFontSizeMultiplier={1.1}>{toAr(item.ayahs.length)} آية · {dl ? 'محفوظة على الجهاز' : 'تيار نت'}</Text>
                </TouchableOpacity>
                {p !== undefined ? (
                  <View style={s.dlBox}>
                    <Text style={s.dlPct} maxFontSizeMultiplier={1.1}>{Math.round(p * 100)}%</Text>
                    <View style={s.dlTrack}><View style={[s.dlFill, { width: `${Math.round(p * 100)}%` }]} /></View>
                  </View>
                ) : dl ? (
                  <View style={s.doneIcon}><Icon name="check" size={15} color={colors.primary} /></View>
                ) : (
                  <TouchableOpacity onPress={() => save(item.n)} hitSlop={10} style={s.dlBtn}>
                    <Icon name="download" size={17} color={colors.gold} />
                  </TouchableOpacity>
                )}
              </Glass>
            );
          }}
        />
        <Text style={s.credit}>التلاوات من شبكة القرآن المفتوحة cdn.islamic.network</Text>
      </View>
      {track && (
        <PlayerBar
          key={`${reciter}-${track.n}`}
          uri={track.uri}
          saved={isDl(track.n)}
          title={`${nameOf(track.n)} · ${recName}`}
          onClose={() => setTrack(null)}
          onPrev={() => step(-1)}
          onNext={() => step(1)}
        />
      )}
    </Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { flex: 1, paddingHorizontal: 16, paddingTop: 4 },
  hint: { color: colors.muted, fontSize: 12, textAlign: 'center', marginBottom: 10, marginTop: 2 },
  chips: { flexDirection: 'row-reverse', flexWrap: 'wrap', gap: 8, marginBottom: 12 },
  chip: { paddingHorizontal: 14, paddingVertical: 9, borderRadius: 18, borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  chipOn: { borderColor: colors.gold, backgroundColor: colors.gold + '22' },
  chipTxt: { color: colors.muted, fontSize: 13.5 },
  chipTxtOn: { color: colors.gold, fontWeight: '600' },
  row: { flexDirection: 'row-reverse', alignItems: 'center', marginBottom: 8, paddingVertical: 11, paddingHorizontal: 13, gap: 12 },
  rowOn: { borderColor: colors.gold },
  badge: { width: 38, height: 38, borderRadius: 13, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  badgeOn: { backgroundColor: colors.gold + '22', borderColor: colors.gold },
  badgeTxt: { color: colors.gold, fontSize: 14, fontWeight: '600', fontVariant: ['tabular-nums'] },
  name: { color: colors.text, fontSize: 18, textAlign: 'right', writingDirection: 'rtl' },
  sub: { color: colors.muted, fontSize: 11.5, textAlign: 'right', marginTop: 2 },
  dlBtn: { width: 36, height: 36, borderRadius: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  doneIcon: { width: 30, height: 30, borderRadius: 10, alignItems: 'center', justifyContent: 'center' },
  dlBox: { width: 62, alignItems: 'center', gap: 4 },
  dlPct: { color: colors.gold, fontSize: 11.5, fontVariant: ['tabular-nums'] },
  dlTrack: { width: 54, height: 4, borderRadius: 3, backgroundColor: colors.glassBorder, overflow: 'hidden' },
  dlFill: { height: 4, backgroundColor: colors.gold },
  credit: { color: colors.muted, fontSize: 10.5, textAlign: 'center', paddingTop: 6 },
  barWrap: { position: 'absolute', left: 12, right: 12 },
  bar: { paddingVertical: 12, paddingHorizontal: 14 },
  barTop: { flexDirection: 'row-reverse', alignItems: 'center', gap: 10 },
  barText: { flex: 1, alignItems: 'flex-end' },
  barTitle: { color: colors.text, fontSize: 14.5, fontWeight: '600', textAlign: 'right', writingDirection: 'rtl' },
  barSub: { color: colors.muted, fontSize: 10.5, marginTop: 2, textAlign: 'right' },
  close: { width: 30, height: 30, borderRadius: 15, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  skip: { width: 40, height: 40, alignItems: 'center', justifyContent: 'center' },
  progressRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 8, marginTop: 10 },
  track: { flex: 1, height: 5, borderRadius: 4, backgroundColor: colors.glassBorder, overflow: 'hidden' },
  trackFill: { flex: 1, flexDirection: 'row-reverse' },
  trackDone: { height: 5, backgroundColor: colors.gold, borderRadius: 4 },
  time: { color: colors.muted, fontSize: 10.5, fontVariant: ['tabular-nums'], minWidth: 30, textAlign: 'center' },
  controls: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'center', gap: 26, marginTop: 6 },
  playBtn: { width: 50, height: 50, borderRadius: 25, backgroundColor: colors.gold, alignItems: 'center', justifyContent: 'center' },
  playIcon: { width: 0, height: 0, borderTopWidth: 9, borderBottomWidth: 9, borderRightWidth: 15, borderTopColor: 'transparent', borderBottomColor: 'transparent', borderRightColor: colors.bgTop, marginRight: -3 },
  pauseIcon: { flexDirection: 'row', gap: 5 },
  pauseBar: { width: 5, height: 16, borderRadius: 2, backgroundColor: colors.bgTop },
}));
