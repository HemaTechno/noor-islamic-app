import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { View, Text, ScrollView, FlatList, Modal, TouchableOpacity, StyleSheet, PermissionsAndroid, Platform, Animated, Easing } from 'react-native';
import * as FileSystem from 'expo-file-system/legacy';
import * as Font from 'expo-font';
import * as Haptics from 'expo-haptics';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Glass } from '../components/Glass';
import { Icon } from '../components/Icon';
import { Segmented, Stepper } from '../components/ui';
import { colors, lazyStyles } from '../theme';
import { tarteelInit, tarteelStart, tarteelPoll, tarteelStop, tarteelCancel } from '../native';
import { align, firstProblem, hearWords, refWords, AlignResult } from '../tarteelAlign';

type Surah = { n: number; name: string; ayahs: string[] };
const QURAN: Surah[] = require('../data/quran.json');
const toAr = (n: number) => n.toLocaleString('ar-EG');
const FONT = 'AmiriQuran';
const MAX_AYAHS = 12;
const BAD = '#FF6B6B';

const MODEL_BASE = 'https://huggingface.co/Abdou/quran-asr-small/resolve/main/';
const DIR = (FileSystem.documentDirectory || '') + 'tarteel/';
const MODEL_MIN = 30_000_000;
const plain = (u: string) => u.replace(/^file:\/\//, '');

async function modelPresent() {
  try {
    const m = await FileSystem.getInfoAsync(DIR + 'model.int8.onnx');
    const t = await FileSystem.getInfoAsync(DIR + 'tokens.txt');
    return !!m.exists && ((m as any).size || 0) > MODEL_MIN && !!t.exists;
  } catch { return false; }
}

export default function TarteelScreen() {
  const [fontReady, setFontReady] = useState(false);
  const [stage, setStage] = useState<'check' | 'need' | 'download' | 'loading' | 'ready' | 'fail'>('check');
  const [prog, setProg] = useState(0);
  const [failMsg, setFailMsg] = useState('');
  const [mode, setMode] = useState<'fix' | 'hifz'>('fix');
  const [sn, setSn] = useState(1);
  const [from, setFrom] = useState(1);
  const [to, setTo] = useState(1);
  const [pick, setPick] = useState(false);
  const [rec, setRec] = useState(false);
  const [busy, setBusy] = useState(false);
  const [heard, setHeard] = useState('');
  const [done, setDone] = useState(false);
  const [shown, setShown] = useState<Record<number, boolean>>({});
  const pulse = useRef(new Animated.Value(0)).current;
  const timer = useRef<any>(null);
  const dl = useRef<FileSystem.DownloadResumable | null>(null);

  const surah = QURAN[sn - 1];
  const total = surah.ayahs.length;
  const ref = useMemo(() => refWords(surah, from, to), [surah, from, to]);
  // a word once confirmed as heard stays green for the whole take; while recording, errors are not shown live (only at the stop)
  const sticky = useRef<Record<number, { status: 'ok' | 'close'; heard?: string }>>({});
  const res: AlignResult | null = useMemo(() => {
    if (!heard && !done) return null;
    const live = rec && !done;
    const a = align(ref, hearWords(heard, ref, from === 1), live);
    const words = a.words.map((w, i) => {
      if (w.status === 'ok' || w.status === 'close') { sticky.current[i] = { status: w.status, heard: w.heard }; return w; }
      const k = sticky.current[i];
      if (k) return { ref: w.ref, status: k.status, heard: k.heard };
      if (live && (w.status === 'wrong' || w.status === 'missing')) return { ref: w.ref, status: 'pending' as const };
      return w;
    });
    const counts = { ok: 0, close: 0, wrong: 0, missing: 0, pending: 0 };
    words.forEach((w) => { counts[w.status]++; });
    return { ...a, words, counts };
  }, [ref, heard, from, done, rec]);
  const bad = res ? firstProblem(res) : -1;

  useEffect(() => {
    Font.loadAsync({ [FONT]: require('../../assets/fonts/AmiriQuran.ttf') }).then(() => setFontReady(true)).catch(() => {});
    AsyncStorage.getItem('tarteel-sel').then((v) => {
      try { if (v) { const o = JSON.parse(v); setSn(o.sn); setFrom(o.from); setTo(o.to); } } catch {}
    });
    (async () => {
      if (await modelPresent()) load(); else setStage('need');
    })();
    return () => { clearInterval(timer.current); tarteelCancel(); dl.current?.pauseAsync().catch(() => {}); };
  }, []);

  const load = async () => {
    setStage('loading');
    const e = await tarteelInit(plain(DIR));
    if (e) { setFailMsg(e); setStage('fail'); } else setStage('ready');
  };

  const download = async () => {
    setStage('download'); setProg(0);
    try {
      await FileSystem.makeDirectoryAsync(DIR, { intermediates: true }).catch(() => {});
      await FileSystem.downloadAsync(MODEL_BASE + 'tokens.txt', DIR + 'tokens.txt');
      const job = FileSystem.createDownloadResumable(MODEL_BASE + 'model.int8.onnx', DIR + 'model.int8.onnx', {}, (p) => {
        if (p.totalBytesExpectedToWrite > 0) setProg(p.totalBytesWritten / p.totalBytesExpectedToWrite);
      });
      dl.current = job;
      await job.downloadAsync();
      if (await modelPresent()) await load();
      else { setFailMsg('التنزيل ما اكتملش. جرّب تاني مع نت أحسن.'); setStage('fail'); }
    } catch (e: any) {
      setFailMsg('تعذّر التنزيل. اتأكد من النت وجرّب تاني.'); setStage('fail');
    }
  };

  const setSel = (n: number, f: number, t: number) => {
    setSn(n); setFrom(f); setTo(t);
    AsyncStorage.setItem('tarteel-sel', JSON.stringify({ sn: n, from: f, to: t }));
  };

  const reset = () => { sticky.current = {}; setHeard(''); setDone(false); setShown({}); };

  const startRec = async () => {
    if (busy) return;
    if (Platform.OS === 'android') {
      const g = await PermissionsAndroid.request(PermissionsAndroid.PERMISSIONS.RECORD_AUDIO);
      if (g !== PermissionsAndroid.RESULTS.GRANTED) { setFailMsg('محتاجين إذن الميكروفون عشان نسمع تلاوتك. فعّله من إعدادات التطبيق.'); setStage('fail'); return; }
    }
    reset();
    const e = tarteelStart();
    if (e) { setFailMsg(e); setStage('fail'); return; }
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium).catch(() => {});
    setRec(true);
    timer.current = setInterval(() => {
      const p = tarteelPoll();
      if (!p) return;
      setHeard(p.text);
      Animated.timing(pulse, { toValue: p.level, duration: 140, easing: Easing.out(Easing.quad), useNativeDriver: true }).start();
      if (!p.rec) stopRec();
    }, 180);
  };

  const stopRec = async () => {
    clearInterval(timer.current);
    if (busy) return;
    setBusy(true); setRec(false);
    Animated.timing(pulse, { toValue: 0, duration: 200, useNativeDriver: true }).start();
    const t = await tarteelStop();
    setHeard(t); setDone(true); setBusy(false);
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
  };

  const ff = fontReady ? { fontFamily: FONT } : null;

  // ---------- setup / error states ----------
  if (stage !== 'ready') {
    return (
      <ScrollView contentContainerStyle={{ padding: 18, paddingBottom: 160 }}>
        <Glass strong style={s.hero}>
          <View style={s.heroIcon}><Icon name="mic" size={30} color={colors.gold} /></View>
          <Text style={s.heroTitle}>ترتيل</Text>
          <Text style={s.heroSub}>اقرأ بصوتك والتطبيق يسمعك ويقولك أخطأت في أنهي كلمة. بدون نت بعد أول تحميل.</Text>
          {stage === 'check' || stage === 'loading' ? <Text style={s.note}>{stage === 'loading' ? 'بنجهّز النموذج…' : '…'}</Text> : null}
          {stage === 'need' && (
            <>
              <Text style={s.note}>محتاج تحميل نموذج التعرّف على التلاوة مرة واحدة فقط (حوالي ٣٦ ميجا). بعدها كل حاجة شغالة أوفلاين.</Text>
              <TouchableOpacity activeOpacity={0.85} onPress={download} style={s.cta}>
                <Icon name="download" size={18} color="#0B1512" />
                <Text style={s.ctaTxt}>تحميل النموذج</Text>
              </TouchableOpacity>
            </>
          )}
          {stage === 'download' && (
            <View style={{ width: '100%', marginTop: 14 }}>
              <View style={s.track}><View style={[s.fill, { width: `${Math.round(prog * 100)}%` }]} /></View>
              <Text style={s.note}>{toAr(Math.round(prog * 100))}٪</Text>
            </View>
          )}
          {stage === 'fail' && (
            <>
              <Text style={[s.note, { color: colors.gold }]}>{failMsg}</Text>
              <TouchableOpacity activeOpacity={0.85} onPress={() => { setFailMsg(''); (async () => { if (await modelPresent()) load(); else setStage('need'); })(); }} style={s.cta}>
                <Text style={s.ctaTxt}>حاول تاني</Text>
              </TouchableOpacity>
            </>
          )}
        </Glass>
      </ScrollView>
    );
  }

  // ---------- main ----------
  const statusOf = (i: number) => (res ? res.words[i].status : 'pending');
  const heardAny = !!res && res.heardCount > 0;
  const recited = res ? res.counts.ok + res.counts.close + res.counts.wrong + res.counts.missing : 0;
  const realExtras = res ? res.extras.filter((e) => !e.repeat) : [];
  const repeats = res ? res.extras.filter((e) => e.repeat) : [];
  const pct = recited > 0 && res ? Math.round(((res.counts.ok + res.counts.close * 0.5) / (recited + realExtras.length)) * 100) : 0;

  const wordNodes: React.ReactNode[] = [];
  let lastAyah = 0;
  ref.forEach((w, i) => {
    if (w.ayah !== lastAyah) {
      if (lastAyah) wordNodes.push(<Text key={'e' + lastAyah} style={[s.mark, ff]}> ﴿{toAr(lastAyah)}﴾ </Text>);
      lastAyah = w.ayah;
    }
    const st = statusOf(i);
    let style: any = s.w;
    let txt = w.text;
    if (mode === 'fix' || done) {
      if (st === 'ok') style = [s.w, { color: colors.primary }];
      else if (st === 'close') style = [s.w, { color: colors.gold }];
      else if (st === 'wrong' || st === 'missing') style = [s.w, { color: BAD, textDecorationLine: 'underline' }];
      else style = [s.w, { color: heardAny ? colors.muted : colors.text }];
    } else {
      const first = i === bad;
      if (first) style = [s.w, { color: BAD, textDecorationLine: 'underline' }];
      else if ((st === 'ok' || st === 'close') && (bad < 0 || i < bad))  style = [s.w, { color: colors.primary }];
      else if (shown[i]) style = [s.w, { color: colors.gold }];
      else { txt = '•'.repeat(Math.max(2, Math.min(7, Math.round(w.norm.length * 0.9)))); style = [s.w, { color: colors.muted, letterSpacing: 2 }]; }
    }
    wordNodes.push(
      <Text key={i} style={[style, ff]} onPress={mode === 'hifz' && !done ? () => setShown((x) => ({ ...x, [i]: !x[i] })) : undefined}>{txt}{' '}</Text>,
    );
  });
  if (lastAyah) wordNodes.push(<Text key={'e' + lastAyah} style={[s.mark, ff]}> ﴿{toAr(lastAyah)}﴾</Text>);

  const scale = pulse.interpolate({ inputRange: [0, 1], outputRange: [1, 1.5] });
  const glow = pulse.interpolate({ inputRange: [0, 1], outputRange: [0.15, 0.5] });

  return (
    <View style={{ flex: 1 }}>
      <ScrollView contentContainerStyle={{ padding: 16, paddingBottom: 16 }}>
        <Segmented items={[{ id: 'fix', label: 'تصحيح الكلمات', icon: 'check' }, { id: 'hifz', label: 'وضع الحفظ', icon: 'bookmark' }]} value={mode} onChange={(m) => { setMode(m as any); setShown({}); }} />

        <Glass style={{ marginTop: 12, padding: 14 }}>
          <TouchableOpacity activeOpacity={0.8} onPress={() => !rec && setPick(true)} style={s.pickRow}>
            <Icon name="chevL" size={18} color={colors.gold} />
            <Text style={s.pickName}>{surah.name}</Text>
            <Text style={s.pickLbl}>السورة</Text>
          </TouchableOpacity>
          <Stepper label="من آية" value={from} min={1} max={total} fmt={toAr} onChange={(v) => { if (rec) return; setSel(sn, v, Math.min(Math.max(to, v), v + MAX_AYAHS - 1, total)); reset(); }} />
          <Stepper label="إلى آية" value={to} min={from} max={Math.min(total, from + MAX_AYAHS - 1)} fmt={toAr} onChange={(v) => { if (rec) return; setSel(sn, from, v); reset(); }} />
        </Glass>

        <Glass strong style={{ marginTop: 12, padding: 18 }}>
          <Text style={[s.text, ff]}>{wordNodes}</Text>
          {mode === 'hifz' && !heardAny && <Text style={s.hint}>النص مخفي. اضغط الميكروفون وابدأ احفظ. تقدر تلمس أي كلمة تظهرها.</Text>}
          {mode === 'fix' && !heardAny && <Text style={s.hint}>اضغط الميكروفون واقرأ الآيات. الكلمة الصح بتخضرّ والغلط بيحمرّ.</Text>}
        </Glass>

        {(rec || heardAny) && (
          <Glass style={{ marginTop: 12, padding: 12 }}>
            <Text style={s.live}>{heard ? 'سمعنا: ' + heard : 'ابدأ القراءة… بنسمعك'}</Text>
          </Glass>
        )}

        {res && heardAny && (
          <Glass style={{ marginTop: 12, padding: 14 }}>
            {done && <Text style={s.cheer}>{pct >= 95 ? 'ما شاء الله، قراءة ممتازة' : pct >= 80 ? 'ما شاء الله، قراءة حلوة' : pct >= 50 ? 'بداية طيبة، شوية كلمات بس تراجعها' : 'خطوة حلوة. جرّب تاني على مهلك'}</Text>}
            {done && <Text style={s.score}>{toAr(pct)}٪ صحيحة <Text style={s.scoreSub}>({toAr(res.counts.ok + res.counts.close)} من {toAr(recited + realExtras.length)} كلمة)</Text></Text>}
            {mode === 'hifz' && bad >= 0 && (
              <Text style={s.line}>وقفت عند كلمة: <Text style={[s.lineW, ff]}>{ref[bad].text}</Text></Text>
            )}
            {mode === 'fix' && res.words.map((w, i) => (w.status === 'wrong' ? (
              <Text key={'w' + i} style={s.line}>قلت <Text style={[s.lineW, { color: colors.gold }]}>{w.heard}</Text> والصح <Text style={[s.lineW, ff]}>{w.ref.text}</Text></Text>
            ) : w.status === 'missing' ? (
              <Text key={'w' + i} style={s.line}>فاتتك كلمة <Text style={[s.lineW, ff]}>{w.ref.text}</Text></Text>
            ) : null))}
            {mode === 'fix' && realExtras.map((e, i) => (
              <Text key={'x' + i} style={s.line}>سمعنا كلمة زيادة: <Text style={[s.lineW, { color: colors.gold }]}>{e.heard}</Text></Text>
            ))}
            {repeats.length > 0 && <Text style={s.line}>تكرار (مش غلط): <Text style={s.lineW}>{repeats.map((e) => e.heard).join(' ')}</Text></Text>}
            {done && mode === 'fix' && res.counts.wrong + res.counts.missing + realExtras.length === 0 && <Text style={s.line}>ما لقيناش أخطاء. ما شاء الله.</Text>}
            <Text style={s.fine}>التعرّف الآلي مش معصوم ويمكن يغلط في السمع، خصوصًا مع الضوضاء. ده مساعد للمراجعة، مش بديل للمعلّم، وما بيحكمش على أحكام التجويد.</Text>
          </Glass>
        )}
      </ScrollView>

      <View style={s.micWrap}>
        <View style={s.micRow}>
        <View style={s.micBox}>
        <Animated.View style={[s.halo, { opacity: glow, transform: [{ scale }] }]} />
        <TouchableOpacity activeOpacity={0.85} onPress={rec ? stopRec : startRec} disabled={busy}
          style={[s.mic, { backgroundColor: rec ? BAD : colors.primary }]}>
          <Icon name={rec ? 'close' : 'mic'} size={28} color="#0B1512" />
        </TouchableOpacity>
        </View>
        <Text style={s.micLbl}>{busy ? 'بنراجع…' : rec ? 'بنسمعك… اضغط للإيقاف' : heardAny ? 'اضغط لإعادة المحاولة' : 'اضغط وابدأ القراءة'}</Text>
        </View>
      </View>

      <Modal visible={pick} transparent animationType="fade" onRequestClose={() => setPick(false)}>
        <View style={s.modalBg}>
          <Glass strong style={s.modal}>
            <FlatList
              data={QURAN}
              keyExtractor={(x) => String(x.n)}
              renderItem={({ item }) => (
                <TouchableOpacity style={s.srow} onPress={() => { setSel(item.n, 1, Math.min(item.ayahs.length, MAX_AYAHS)); reset(); setPick(false); }}>
                  <Text style={s.snum}>{toAr(item.n)}</Text>
                  <Text style={s.sname}>{item.name}</Text>
                  <Text style={s.scount}>{toAr(item.ayahs.length)} آية</Text>
                </TouchableOpacity>
              )}
            />
          </Glass>
          <TouchableOpacity onPress={() => setPick(false)} style={s.close}><Text style={{ color: colors.text }}>إغلاق</Text></TouchableOpacity>
        </View>
      </Modal>
    </View>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  hero: { padding: 22, alignItems: 'center' },
  heroIcon: { width: 64, height: 64, borderRadius: 32, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.primary + '30', borderWidth: 1, borderColor: colors.primary + '66' },
  heroTitle: { color: colors.gold, fontSize: 26, fontWeight: '700', marginTop: 10 },
  heroSub: { color: colors.text, fontSize: 15, textAlign: 'center', marginTop: 8, lineHeight: 24 },
  note: { color: colors.muted, fontSize: 13.5, textAlign: 'center', marginTop: 12, lineHeight: 21 },
  cta: { flexDirection: 'row', alignItems: 'center', gap: 8, marginTop: 16, backgroundColor: colors.primary, paddingHorizontal: 22, paddingVertical: 12, borderRadius: 26 },
  ctaTxt: { color: '#0B1512', fontSize: 15.5, fontWeight: '700' },
  track: { height: 8, borderRadius: 4, backgroundColor: colors.glass, overflow: 'hidden' },
  fill: { height: 8, borderRadius: 4, backgroundColor: colors.primary },
  pickRow: { flexDirection: 'row', alignItems: 'center', paddingVertical: 8 },
  pickName: { color: colors.gold, fontSize: 18, fontWeight: '600', flex: 1, textAlign: 'right', paddingRight: 8 },
  pickLbl: { color: colors.text, fontSize: 14.5 },
  text: { fontSize: 29, lineHeight: 58, textAlign: 'right', writingDirection: 'rtl', color: colors.text },
  w: { fontSize: 29 },
  mark: { color: colors.gold, fontSize: 22 },
  live: { color: colors.muted, fontSize: 14, textAlign: 'right', lineHeight: 22 },
  hint: { color: colors.muted, textAlign: 'center', fontSize: 12.5, marginTop: 10, lineHeight: 19 },
  cheer: { color: colors.primary, fontSize: 16, fontWeight: '600', textAlign: 'right', marginBottom: 6 },
  score: { color: colors.gold, fontSize: 22, fontWeight: '700', textAlign: 'right' },
  scoreSub: { color: colors.muted, fontSize: 13, fontWeight: '400' },
  line: { color: colors.text, fontSize: 15, textAlign: 'right', marginTop: 8, lineHeight: 26 },
  lineW: { fontSize: 19, fontWeight: '600' },
  fine: { color: colors.muted, fontSize: 11.5, textAlign: 'right', marginTop: 14, lineHeight: 18 },
  micWrap: { alignItems: 'center', paddingTop: 8, paddingBottom: 104 },
  micRow: { flexDirection: 'row', alignItems: 'center', gap: 12 },
  micBox: { width: 64, height: 64, alignItems: 'center', justifyContent: 'center' },
  halo: { position: 'absolute', width: 64, height: 64, borderRadius: 32, backgroundColor: colors.primary },
  mic: { width: 64, height: 64, borderRadius: 32, alignItems: 'center', justifyContent: 'center', shadowColor: '#000', shadowOpacity: 0.35, shadowRadius: 12, elevation: 8 },
  micLbl: { color: colors.text, fontSize: 13, backgroundColor: colors.card, paddingHorizontal: 12, paddingVertical: 4, borderRadius: 12, overflow: 'hidden' },
  modalBg: { flex: 1, backgroundColor: 'rgba(0,0,0,0.6)', padding: 18, justifyContent: 'center' },
  modal: { maxHeight: '78%', padding: 6 },
  srow: { flexDirection: 'row', alignItems: 'center', paddingVertical: 12, paddingHorizontal: 12, borderBottomWidth: StyleSheet.hairlineWidth, borderBottomColor: colors.glassBorder },
  snum: { color: colors.gold, width: 34, fontSize: 14 },
  sname: { color: colors.text, fontSize: 17, flex: 1, textAlign: 'right' },
  scount: { color: colors.muted, fontSize: 12, marginLeft: 10 },
  close: { alignSelf: 'center', marginTop: 12, paddingHorizontal: 26, paddingVertical: 10, borderRadius: 22, backgroundColor: colors.glassStrong },
}));
