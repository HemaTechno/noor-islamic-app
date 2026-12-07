import React, { useEffect, useMemo, useState } from 'react';
import { useFocusEffect } from '@react-navigation/native';
import { View, Text, FlatList, ScrollView, Modal, TouchableOpacity, StyleSheet } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import * as Haptics from 'expo-haptics';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Screen, Glass } from '../components/Glass';
import { Icon } from '../components/Icon';
import { colors, lazyStyles } from '../theme';
import { showDialog } from '../components/Dialog';
import {
  RECITERS, surahUrl, downloadAll, cancelDownload, cancelAllDownloads, fileFor, isDownloaded, downloadedList, downloadSurah, deleteSurah, getReciter, setReciter,
} from '../quranAudio';
import { QURAN_NEXT, QURAN_PREV, QURAN_STOP, QURAN_TOGGLE, QuranState, quranCommand, quranPicked, quranPlay, quranSeek, quranSetReciter, quranState } from '../native';

type Surah = { n: number; name: string; ayahs: string[] };
const QURAN: Surah[] = require('../data/quran.json');
const toAr = (n: number) => n.toLocaleString('ar-EG');
const fmt = (sec: number) => {
  const t = Math.max(0, Math.floor(sec || 0));
  return `${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}`;
};

function PlayerBar({ st, title, saved, onClose, onToggle, onPrev, onNext, onSeek }: {
  st: QuranState; title: string; saved: boolean;
  onClose: () => void; onToggle: () => void; onPrev: () => void; onNext: () => void; onSeek: (sec: number) => void;
}) {
  const [w, setW] = useState(0);
  const ins = useSafeAreaInsets();
  const dur = st.duration / 1000;
  const cur = Math.min(st.position / 1000, dur || 0);
  const pct = dur > 0 ? Math.min(1, cur / dur) : 0;

  return (
    <View style={[s.barWrap, { bottom: Math.max(12, ins.bottom + 4) + 60 + 14 }]}>
      <Glass strong style={[s.bar, { backgroundColor: colors.card }]}>
        <View style={s.barTop}>
          <View style={s.barText}>
            <Text style={s.barTitle} numberOfLines={1} maxFontSizeMultiplier={1.1}>{title}</Text>
            <Text style={s.barSub} maxFontSizeMultiplier={1.05}>{saved ? 'محفوظة على الجهاز · تشتغل بدون نت' : 'بتشتغل أون لاين'}</Text>
          </View>
          <TouchableOpacity onPress={onClose} hitSlop={12} style={s.close}>
            <Icon name="close" size={15} color={colors.muted} />
          </TouchableOpacity>
        </View>
        <View style={s.progressRow}>
          <Text style={s.time} allowFontScaling={false}>{fmt(cur)}</Text>
          <TouchableOpacity
            activeOpacity={1}
            style={s.track}
            onLayout={(e) => setW(e.nativeEvent.layout.width)}
            onPress={(e) => { if (dur > 0 && w > 0) onSeek((e.nativeEvent.locationX / w) * dur); }}>
            <View style={s.trackFill}><View style={[s.trackDone, { width: `${pct * 100}%` }]} /></View>
          </TouchableOpacity>
          <Text style={s.time} allowFontScaling={false}>{fmt(dur)}</Text>
        </View>
        <View style={s.controls}>
          <TouchableOpacity onPress={onPrev} hitSlop={12} style={s.skip}>
            <Icon name="chevR" size={20} color={colors.text} />
          </TouchableOpacity>
          <TouchableOpacity onPress={onToggle} style={s.playBtn} activeOpacity={0.85}>
            {st.playing ? (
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
  const [pick, setPick] = useState(false);
  const [ready, setReady] = useState(false);
  const [downloaded, setDownloaded] = useState<number[]>([]);
  const [busy, setBusy] = useState<Record<number, number>>({});
  const [st, setSt] = useState<QuranState | null>(null);
  const [favs, setFavs] = useState<number[]>([]);
  const [onlyFav, setOnlyFav] = useState(false);
  const [sleepAt, setSleepAt] = useState<number | null>(null);
  const [, setTick] = useState(0);
  useEffect(() => { AsyncStorage.getItem('quran-favs').then((v) => { try { if (v) setFavs(JSON.parse(v)); } catch {} }); }, []);
  const toggleFav = (n: number) => {
    Haptics.selectionAsync();
    setFavs((f) => {
      const nx = f.indexOf(n) >= 0 ? f.filter((x) => x !== n) : [...f, n];
      AsyncStorage.setItem('quran-favs', JSON.stringify(nx)).catch(() => {});
      return nx;
    });
  };
  useEffect(() => {
    if (!sleepAt) return;
    const id = setInterval(() => {
      if (Date.now() >= sleepAt) { quranCommand(QURAN_STOP); setSleepAt(null); } else setTick((t) => t + 1);
    }, 15000);
    return () => clearInterval(id);
  }, [sleepAt]);
  const setSleep = (min: number) => {
    Haptics.selectionAsync();
    setSleepAt(min > 0 ? Date.now() + min * 60000 : null);
  };

  useEffect(() => {
    (async () => {
      let r = await getReciter();
      // the lock-screen picker can change the reciter while the app is closed: adopt it here
      try {
        const picked = quranPicked();
        if (picked && picked.reciter && RECITERS.some((x) => x.id === picked.reciter) && picked.reciter !== r) {
          r = picked.reciter;
          await setReciter(r);
        }
      } catch {}
      setRec(r);
      setDownloaded(await downloadedList(r));
      setReady(true);
    })();
  }, []);

  useEffect(() => {
    // poll the player, but only re-render when something actually changed: setting a fresh object every 700 ms
    // re-rendered the whole audio screen (and its lists) while the player was idle
    const same = (x: any, y: any) => x === y || (!!x && !!y && x.playing === y.playing && x.count === y.count && x.index === y.index && x.duration === y.duration && x.position === y.position);
    const id = setInterval(() => { const nx = quranState(); setSt((p: any) => (same(p, nx) ? p : nx)); }, 700);
    setSt(quranState());
    return () => clearInterval(id);
  }, []);

  useEffect(() => {
    if (!ready) return;
    downloadedList(reciter).then(setDownloaded);
  }, [reciter]);

  // coming back to the screen re-reads the folder: files added elsewhere (or by a restore) show up without a restart
  useFocusEffect(React.useCallback(() => {
    if (!ready) return;
    downloadedList(reciter).then(setDownloaded).catch(() => {});
  }, [ready, reciter]));

  const isDl = (n: number) => downloaded.indexOf(n) >= 0;
  const [bulk, setBulk] = useState<{ done: number; total: number } | null>(null);
  const stopBulk = React.useRef(false);
  const runBulk = async () => {
    stopBulk.current = false;
    setBulk({ done: 0, total: 114 - downloaded.length });
    try {
      await downloadAll(reciter, (d, t) => setBulk({ done: d, total: t }), () => stopBulk.current);
    } finally {
      setBulk(null);
      setDownloaded(await downloadedList(reciter));
    }
  };
  const askBulk = () => {
    if (bulk) { stopBulk.current = true; cancelAllDownloads(); return; }
    const left = 114 - downloaded.length;
    if (left <= 0) { showDialog({ title: 'المصحف كله محمّل', body: 'كل السور محفوظة على الجهاز لهذا الشيخ.', icon: 'check' }); return; }
    showDialog({
      title: 'تحميل المصحف كامل؟',
      body: `هينزّل ${toAr(left)} سورة للشيخ ده. الحجم كبير (حوالي ٥٠٠ ميجا أو أكتر)، فيُفضّل واي فاي ومساحة فاضية. تقدر توقفه في أي وقت.`,
      icon: 'download',
      buttons: [
        { text: 'إلغاء', style: 'ghost' },
        { text: 'ابدأ التحميل', onPress: () => { runBulk(); } },
      ],
    });
  };

  const play = (n: number) => {
    Haptics.selectionAsync();
    const items = QURAN.map((q) => ({
      uri: isDl(q.n) ? fileFor(reciter, q.n) : surahUrl(reciter, q.n),
      title: q.name,
      artist: (RECITERS.find((r) => r.id === reciter) || RECITERS[0]).name,
    }));
    quranSetReciter(reciter);
    quranPlay(JSON.stringify(items), n - 1);
    setTimeout(() => setSt(quranState()), 400);
  };

  useEffect(() => {
    if (ready && initialSurah) play(initialSurah);
  }, [ready, initialSurah]);

  const save = async (n: number) => {
    Haptics.selectionAsync();
    setBusy((b) => ({ ...b, [n]: 0.01 }));
    try {
      await downloadSurah(reciter, n, (p) => setBusy((b) => ({ ...b, [n]: Math.max(0.01, p) })));
      setDownloaded(await downloadedList(reciter));
    } catch (e: any) {
      if (String(e?.message).includes('cancelled')) return;
      showDialog({ title: 'تعذّر التحميل', body: 'اتأكد إنك أون لاين وجرّب تاني.', icon: 'info' });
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
        { text: 'احذف', style: 'danger', onPress: () => { deleteSurah(reciter, n).then(() => downloadedList(reciter).then(setDownloaded)); } },
      ],
    });
  };

  const nameOf = (n: number) => (QURAN[n - 1] ? QURAN[n - 1].name : '');
  const recName = useMemo(() => (RECITERS.find((r) => r.id === reciter) || RECITERS[0]).name, [reciter]);
  const curN = st && st.count > 0 ? st.index + 1 : 0;
  const showBar = !!st && st.count > 0;

  return (
    <Screen>
      <View style={s.container}>
        <Glass strong style={s.banner}>
          <Text style={s.banLabel}>{curN > 0 ? (st && st.playing ? 'يُشغَّل الآن' : 'متوقف مؤقتًا') : 'تلاوة القرآن'}</Text>
          <Text style={s.banName} numberOfLines={1} maxFontSizeMultiplier={1.1}>{curN > 0 ? nameOf(curN) : 'اختر سورة للاستماع'}</Text>
          <Text style={s.banRec} numberOfLines={1} maxFontSizeMultiplier={1.1}>{recName}</Text>
          <View style={s.fchipsRow}>
            <TouchableOpacity onPress={() => { Haptics.selectionAsync(); setOnlyFav(false); }} style={[s.fchip, !onlyFav && s.fchipOn]}><Text style={[s.fchipTxt, !onlyFav && s.fchipTxtOn]}>كل السور</Text></TouchableOpacity>
            <TouchableOpacity onPress={() => { Haptics.selectionAsync(); setOnlyFav(true); }} style={[s.fchip, onlyFav && s.fchipOn]}><Text style={[s.fchipTxt, onlyFav && s.fchipTxtOn]}>{`المفضلة${favs.length ? ' · ' + toAr(favs.length) : ''}`}</Text></TouchableOpacity>
          </View>
          <View style={s.sleepRow}>
            <Icon name="clock" size={14} color={sleepAt ? colors.gold : colors.muted} />
            <Text style={s.sleepLbl}>{sleepAt ? `هيقف بعد ${toAr(Math.max(1, Math.ceil((sleepAt - Date.now()) / 60000)))} د` : 'مؤقت النوم'}</Text>
            {[15, 30, 60].map((m) => (
              <TouchableOpacity key={m} onPress={() => setSleep(m)} style={s.sleepBtn}><Text style={s.sleepTxt}>{toAr(m)}</Text></TouchableOpacity>
            ))}
            {!!sleepAt && <TouchableOpacity onPress={() => setSleep(0)} style={s.sleepBtn}><Icon name="close" size={12} color={colors.muted} /></TouchableOpacity>}
          </View>
        </Glass>
        <TouchableOpacity onPress={() => setPick(true)} activeOpacity={0.8} style={{ flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass, borderRadius: 14, paddingHorizontal: 14, paddingVertical: 12, marginBottom: 8 }}>
          <View style={{ flex: 1, alignItems: 'flex-end' }}>
            <Text style={{ color: colors.muted, fontSize: 11.5 }}>القارئ</Text>
            <Text style={{ color: colors.gold, fontSize: 15.5, fontWeight: '600', marginTop: 2 }} numberOfLines={1}>{recName}</Text>
          </View>
          <Text style={{ color: colors.gold, fontSize: 18, marginRight: 4 }}>{'\u2039'}</Text>
        </TouchableOpacity>
        <Modal visible={pick} transparent animationType="fade" onRequestClose={() => setPick(false)}>
          <TouchableOpacity activeOpacity={1} onPress={() => setPick(false)} style={{ flex: 1, backgroundColor: 'rgba(0,0,0,0.6)', justifyContent: 'flex-end' }}>
            <View style={{ backgroundColor: colors.surface, borderTopLeftRadius: 24, borderTopRightRadius: 24, borderWidth: 1, borderColor: colors.glassBorder, maxHeight: '75%', paddingTop: 14, paddingBottom: 24 }}>
              <Text style={{ color: colors.text, fontSize: 17, fontWeight: '700', textAlign: 'center', marginBottom: 10 }}>اختر القارئ</Text>
              <ScrollView>
                {RECITERS.map((r) => {
                  const on = r.id === reciter;
                  return (
                    <TouchableOpacity key={r.id} activeOpacity={0.75} onPress={() => { setRec(r.id); setReciter(r.id); setPick(false); }} style={{ flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', paddingHorizontal: 20, paddingVertical: 14, backgroundColor: on ? colors.gold + '18' : 'transparent' }}>
                      <Text style={{ color: on ? colors.gold : colors.text, fontSize: 15.5, flex: 1, textAlign: 'right' }}>{r.name}</Text>
                      {on ? <Icon name="check" size={18} color={colors.gold} /> : null}
                    </TouchableOpacity>
                  );
                })}
              </ScrollView>
            </View>
          </TouchableOpacity>
        </Modal>
        <TouchableOpacity onPress={askBulk} activeOpacity={0.8} style={{ flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'center', gap: 8, borderWidth: 1, borderColor: colors.gold, borderRadius: 14, paddingVertical: 9, marginBottom: 10, marginTop: 4 }}>
          <Icon name="download" size={16} color={colors.gold} />
          <Text style={{ color: colors.gold, fontSize: 14 }}>{bulk ? `إيقاف التحميل · ${toAr(bulk.done)}/${toAr(bulk.total)}` : 'تحميل المصحف كامل'}</Text>
        </TouchableOpacity>

        <FlatList
          data={onlyFav ? QURAN.filter((q) => favs.indexOf(q.n) >= 0) : QURAN}
          ListEmptyComponent={<Text style={{ color: colors.muted, textAlign: 'center', marginTop: 30, fontSize: 13 }}>لسه مفيش سور في المفضلة. اضغط على النجمة جنب أي سورة.</Text>}
          keyExtractor={(x) => String(x.n)}
          contentContainerStyle={{ paddingBottom: showBar ? 210 : 150 }}
          renderItem={({ item }) => {
            const p = busy[item.n];
            const dl = isDl(item.n);
            const playing = curN === item.n;
            return (
              <Glass style={[s.row, playing && s.rowOn]} onPress={() => play(item.n)}>
                <View style={[s.badge, playing && s.badgeOn]}>
                  <Text style={s.badgeTxt} maxFontSizeMultiplier={1.1}>{toAr(item.n)}</Text>
                </View>
                <TouchableOpacity onLongPress={() => dl && removeDl(item.n)} activeOpacity={0.8} style={{ flex: 1 }}>
                  <Text style={[s.name, playing && { color: colors.gold }]} numberOfLines={1} maxFontSizeMultiplier={1.15}>{item.name}</Text>
                  <Text style={s.sub} maxFontSizeMultiplier={1.1}>{toAr(item.ayahs.length)} آية · {dl ? 'محفوظة على الجهاز' : 'أون لاين'}</Text>
                </TouchableOpacity>
                <TouchableOpacity onPress={() => toggleFav(item.n)} hitSlop={10} style={{ paddingHorizontal: 8 }}>
                  <Icon name="star" size={17} color={favs.indexOf(item.n) >= 0 ? colors.gold : colors.muted} />
                </TouchableOpacity>
                {p !== undefined ? (
                  <View style={s.dlBox}>
                    <TouchableOpacity onPress={() => cancelDownload(item.n)} hitSlop={10} style={s.dlStop}>
                      <Icon name="close" size={13} color={colors.text} />
                    </TouchableOpacity>
                    <View style={{ alignItems: 'center' }}>
                      <Text style={s.dlPct} maxFontSizeMultiplier={1.1}>{Math.round(p * 100)}%</Text>
                      <View style={s.dlTrack}><View style={[s.dlFill, { width: `${Math.round(p * 100)}%` }]} /></View>
                    </View>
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
      </View>
      {showBar && (
        <PlayerBar
          st={st!}
          saved={isDl(curN)}
          title={`${nameOf(curN)} · ${recName}`}
          onClose={() => { quranCommand(QURAN_STOP); setSt(null); }}
          onToggle={() => { Haptics.selectionAsync(); quranCommand(QURAN_TOGGLE); setTimeout(() => setSt(quranState()), 250); }}
          onPrev={() => { quranCommand(QURAN_PREV); setTimeout(() => setSt(quranState()), 350); }}
          onNext={() => { quranCommand(QURAN_NEXT); setTimeout(() => setSt(quranState()), 350); }}
          onSeek={(sec) => { quranSeek(sec); setTimeout(() => setSt(quranState()), 250); }}
        />
      )}
    </Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  banner: { alignItems: 'center', paddingVertical: 16, paddingHorizontal: 16, marginBottom: 10, borderRadius: 22 },
  banLabel: { color: colors.muted, fontSize: 11.5, letterSpacing: 0.4 },
  banName: { color: colors.gold, fontSize: 30, fontWeight: '600', marginTop: 4, textAlign: 'center' },
  banRec: { color: colors.text, fontSize: 13.5, marginTop: 4, opacity: 0.85 },
  fchipsRow: { flexDirection: 'row-reverse', gap: 8, marginTop: 14 },
  fchip: { paddingHorizontal: 14, paddingVertical: 7, borderRadius: 16, borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  fchipOn: { backgroundColor: colors.gold, borderColor: colors.gold },
  fchipTxt: { color: colors.muted, fontSize: 12.5 },
  fchipTxtOn: { color: '#1A1305', fontWeight: '700' },
  sleepRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 8, marginTop: 12 },
  sleepLbl: { color: colors.muted, fontSize: 12 },
  sleepBtn: { minWidth: 34, height: 28, paddingHorizontal: 8, borderRadius: 10, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder },
  sleepTxt: { color: colors.text, fontSize: 12 },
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
  dlBox: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  dlStop: { width: 26, height: 26, borderRadius: 13, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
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
