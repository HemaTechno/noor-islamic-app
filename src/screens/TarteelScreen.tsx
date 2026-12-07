import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useFocusEffect } from '@react-navigation/native';
import { View, Text, ScrollView, FlatList, Modal, TouchableOpacity, StyleSheet, PermissionsAndroid, Platform, Animated, Easing, Switch, Alert } from 'react-native';
import { useAudioPlayer, useAudioPlayerStatus } from 'expo-audio';
import * as FileSystem from 'expo-file-system/legacy';
import * as Font from 'expo-font';
import * as Haptics from 'expo-haptics';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Glass } from '../components/Glass';
import { Icon } from '../components/Icon';
import { Segmented, Stepper } from '../components/ui';
import { colors, lazyStyles } from '../theme';
import { tarteelInit, tarteelStart, tarteelPoll, tarteelStop, tarteelCancel } from '../native';
import { align, firstProblem, hearWords, refWords, scoreOf, byAyah, confidence, AlignResult, Aligned } from '../tarteelAlign';
import { recordTake, summary as hifzSummary, dueRange, nextNew } from '../hifz';
import { SHEIKHS, getSheikh, setSheikh, savedCount, surahBytes, downloadSurah as dlAyahs, deleteSurah as delAyahs, playUri, errTone, isFull } from '../sheikh';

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
  const [fixedTxt, setFixedTxt] = useState('');
  const [revealed, setRevealed] = useState(false);
  const [hifzReveal, setHifzReveal] = useState(false);
  const [done, setDone] = useState(false);
  const [shown, setShown] = useState<Record<number, boolean>>({});
  // every word in the range is already on screen: the hint button says so and stops taking presses
  const [hintNone, setHintNone] = useState(false);
  const [strict, setStrict] = useState(false);
  const [errSound, setErrSound] = useState(true);
  const [sheikh, setSheikhId] = useState(SHEIKHS[0].id);
  const [pickSheikh, setPickSheikh] = useState(false);
  const [saved, setSaved] = useState({ have: 0, total: 0 });
  const [hsum, setHsum] = useState({ mutqan: 0, review: 0, due: 0, total: 0 });
  const [dlProg, setDlProg] = useState<{ done: number; total: number } | null>(null);
  const [playing, setPlaying] = useState(false);
  const [halt, setHalt] = useState<{ k: number; at: number } | null>(null);
  const [haltWaited, setHaltWaited] = useState(false);
  const [rev, setRev] = useState(0);
  const haltRef = useRef<{ k: number; at: number } | null>(null);
  const base = useRef({ refStart: 0, off: 0 });
  const frozen = useRef<Record<number, Aligned>>({});
  const errFired = useRef<Record<number, boolean>>({});
  const rawRef = useRef<{ start: number; raw: string[] }>({ start: 0, raw: [] });
  const stopDl = useRef(false);
  const queue = useRef<{ surah: number; list: number[]; idx: number } | null>(null);
  const tone = useAudioPlayer(null);
  const sp = useAudioPlayer(null);
  const spSt = useAudioPlayerStatus(sp);
  const scrollRef = useRef<any>(null);
  const pauseUntil = useRef(0);
  const cardY = useRef(0);
  const viewH = useRef(600);
  const ayahBox = useRef<Record<number, { y: number; h: number }>>({});
  const lastScrolled = useRef(-1);
  const pulse = useRef(new Animated.Value(0)).current;
  const matchPulse = useRef(new Animated.Value(1)).current;
  const resAnim = useRef(new Animated.Value(0)).current;
  const prevRight = useRef(0);
  const timer = useRef<any>(null);
  const dl = useRef<FileSystem.DownloadResumable | null>(null);

  const surah = QURAN[sn - 1];
  const total = surah.ayahs.length;
  const ref = useMemo(() => refWords(surah, from, to), [surah, from, to]);
  // a word once confirmed as heard stays green for the whole take; while recording, errors are not shown live (only at the stop)
  const sticky = useRef<Record<number, { status: 'ok' | 'close'; heard?: string }>>({});
  const hw = useMemo(() => hearWords(heard, ref, from === 1), [heard, ref, from]);
  const lastWords = useRef<Aligned[]>([]);
  const hwRef = useRef<string[]>([]);
  hwRef.current = hw;
  const res: AlignResult | null = useMemo(() => {
    if (!heard && !done) return null;
    const live = rec && !done;
    const b = base.current;
    // at the stop the score covers the whole selected range again, so a stop-when-wrong window can never shrink the result
    const rs = done ? 0 : b.refStart;
    const of = done ? 0 : b.off;
    const sub = align(ref.slice(rs), hw.slice(of), live);
    // a word only turns green when the phrase it was heard in is already closed (the committed text), never because a later
    // word was matched: the model completes known ayahs from a half-heard phrase, so a gap between two matches proves nothing
    const fx = hearWords(fixedTxt, ref, from === 1);
    const subF = align(ref.slice(rs), fx.slice(of), false);
    rawRef.current = { start: rs, raw: sub.words.map((w) => w.status) };
    const words: Aligned[] = ref.map((rw, i) => {
      if (i < rs) return frozen.current[i] || { ref: rw, status: 'pending' as const };
      const w = sub.words[i - rs];
      if (w.status === 'ok' || w.status === 'close') {
        const fs = subF.words[i - rs].status;
        if (!live || fs === 'ok' || fs === 'close') { sticky.current[i] = { status: w.status, heard: w.heard }; return w; }
        return { ref: rw, status: 'pending' as const };
      }
      const k = sticky.current[i];
      if (k) return { ref: rw, status: k.status, heard: k.heard };
      if (haltRef.current && haltRef.current.k === i && w.heard) return { ref: rw, status: 'wrong' as const };
      if (live && (w.status === 'wrong' || w.status === 'missing')) return { ref: rw, status: 'pending' as const };
      return w;
    });
    const counts = { ok: 0, close: 0, wrong: 0, missing: 0, pending: 0 };
    words.forEach((w) => { counts[w.status]++; });
    lastWords.current = words;
    return { ...sub, words, counts, heardCount: hw.length };
  }, [ref, hw, heard, fixedTxt, done, rec, rev]);
  const bad = res ? firstProblem(res) : -1;

  useEffect(() => {
    Font.loadAsync({ [FONT]: require('../../assets/fonts/AmiriQuran.ttf') }).then(() => setFontReady(true)).catch(() => {});
    AsyncStorage.getItem('tarteel-sel').then((v) => {
      try { if (v) { const o = JSON.parse(v); const q = QURAN[o.sn - 1]; if (q) { setSn(o.sn); setFrom(1); setTo(Math.min(q.ayahs.length, MAX_AYAHS)); } } } catch {}
    });
    (async () => {
      if (await modelPresent()) load(); else setStage('need');
    })();
    return () => { clearInterval(timer.current); tarteelCancel(); dl.current?.pauseAsync().catch(() => {}); };
  }, []);


  // saved options
  useEffect(() => {
    AsyncStorage.getItem('tarteel-opts').then((v) => { try { if (v) { const o = JSON.parse(v); setStrict(!!o.strict); setErrSound(o.errSound !== false); } } catch {} });
    getSheikh().then(setSheikhId);
  }, []);
  const saveOpts = (st: boolean, es: boolean) => AsyncStorage.setItem('tarteel-opts', JSON.stringify({ strict: st, errSound: es }));

  const refreshSaved = () => { savedCount(sheikh, sn).then(setSaved).catch(() => {}); };
  // the model files and the saved counts are re-read whenever the screen comes back into view
  useFocusEffect(React.useCallback(() => {
    refreshSaved();
    hifzSummary().then(setHsum).catch(() => {});
    if (stage === 'need') modelPresent().then((ok) => { if (ok) load(); }).catch(() => {});
  }, [stage, sheikh, sn]));
  const refreshHifz = () => { hifzSummary().then(setHsum).catch(() => {}); };
  useEffect(() => { refreshHifz(); }, []);
  // the result arriving: one short fade and rise, no intro
  useEffect(() => {
    if (!done) return;
    resAnim.setValue(0);
    Animated.timing(resAnim, { toValue: 1, duration: 320, easing: Easing.out(Easing.cubic), useNativeDriver: true }).start();
  }, [done]);
  const [next, setNext] = useState<{ from: number; to: number } | null>(null);
  useEffect(() => { if (mode === 'hifz') nextNew(sn, total).then(setNext).catch(() => {}); }, [mode, sn, total, hsum]);
  useEffect(() => { refreshSaved(); }, [sheikh, sn]);
  const [size, setSize] = useState(0);
  useEffect(() => { setSize(0); surahBytes(sheikh, sn).then(setSize).catch(() => {}); }, [sheikh, sn]);
  const mb = (b: number) => toAr(Math.round(b / 104857.6) / 10);

  const askDownload = () => {
    if (dlProg) { stopDl.current = true; return; }
    Alert.alert('تحميل ' + surah.name, 'الحجم حوالي ' + (size ? mb(size) : '؟') + ' ميجا بصوت ' + (SHEIKHS.find((x) => x.id === sheikh)?.name || '') + '. محتاج نت للتحميل بس، وبعدها بتسمعها أوفلاين.', [
      { text: 'إلغاء', style: 'cancel' },
      { text: 'تحميل', onPress: async () => {
        stopDl.current = false; setDlProg({ done: 0, total: total });
        try {
          const r = await dlAyahs(sheikh, sn, (d, t) => setDlProg({ done: d, total: t }), () => stopDl.current);
          if (r.failed > 0 && !stopDl.current) Alert.alert('التحميل ما اكتملش', 'اتأكد من النت وجرّب تاني. اللي نزل اتحفظ.');
        } catch { Alert.alert('تعذّر التحميل', 'اتأكد من النت وجرّب تاني.'); }
        setDlProg(null); refreshSaved();
      } },
    ]);
  };
  const askDelete = () => Alert.alert('مسح التحميل', 'تمسح صوت ' + surah.name + ' من الموبايل؟', [
    { text: 'إلغاء', style: 'cancel' },
    { text: 'مسح', style: 'destructive', onPress: async () => { await delAyahs(sheikh, sn); refreshSaved(); } },
  ]);

  // listening to the sheikh, ayah after ayah
  const playAyah = async (list: number[], idx: number) => {
    if (idx >= list.length) { setPlaying(false); queue.current = null; return; }
    queue.current = { surah: sn, list, idx };
    try {
      const p = await playUri(sheikh, sn, list[idx]);
      sp.replace({ uri: p.uri }); sp.play(); setPlaying(true);
    } catch { setPlaying(false); Alert.alert('تعذّر التشغيل', 'الصوت مش محمّل ومفيش نت. حمّل السورة الأول.'); }
  };
  const listen = async () => {
    if (playing) { sp.pause(); setPlaying(false); queue.current = null; return; }
    const list: number[] = [];
    if (isFull(sheikh)) list.push(1);
    else if (res && bad >= 0 && done) list.push(ref[bad].ayah);
    else for (let a = from; a <= to; a++) list.push(a);
    const p = await playUri(sheikh, sn, list[0]);
    if (!p.local) {
      const net = await fetch('https://cdn.islamic.network/', { method: 'HEAD' }).then(() => true).catch(() => false);
      if (!net) { Alert.alert('مفيش نت', 'الصوت ده مش محمّل على الموبايل. حمّل السورة الأول من الزرار اللي تحت وبعدها تسمعها أوفلاين.'); return; }
    }
    playAyah(list, 0);
  };
  useEffect(() => {
    if (spSt.didJustFinish && queue.current) { const q = queue.current; playAyah(q.list, q.idx + 1); }
  }, [spSt.didJustFinish]);
  useEffect(() => { if (rec && playing) { sp.pause(); setPlaying(false); queue.current = null; } }, [rec]);

  // wrong-word detection: sound once per word, never on repeats; strict mode halts
  useEffect(() => {
    if (!rec || done) return;
    const { start, raw } = rawRef.current;
    if (haltRef.current) {
      if (raw[0] === 'ok' || raw[0] === 'close') { haltRef.current = null; setHalt(null); setHaltWaited(false); }
      else if (hwRef.current.length - base.current.off >= 2 && !haltWaited) setHaltWaited(true);
      return;
    }
    for (let j = 0; j < raw.length; j++) {
      const i = start + j;
      if ((raw[j] !== 'wrong' && raw[j] !== 'missing') || sticky.current[i] || errFired.current[i]) continue;
      let later = 0;
      for (let q = j + 1; q < raw.length; q++) if (raw[q] === 'ok' || raw[q] === 'close') later++;
      if (later < 2) continue;
      errFired.current[i] = true;
      if (errSound) {
        errTone().then((u) => { tone.volume = 0.3; tone.replace({ uri: u }); tone.play(); }).catch(() => {});
        Haptics.notificationAsync(Haptics.NotificationFeedbackType.Warning).catch(() => {});
      }
      if (strict) {
        const w = lastWords.current;
        for (let q = base.current.refStart; q < i; q++) if (w[q]) frozen.current[q] = w[q];
        base.current = { refStart: i, off: hwRef.current.length };
        haltRef.current = { k: i, at: Date.now() }; setHalt({ k: i, at: Date.now() }); setHaltWaited(false); setRevealed(false);
        setRev((x) => x + 1);
      }
      break;
    }
  }, [res, rec]);
  useEffect(() => {
    if (!halt) return;
    const t = setTimeout(() => setHaltWaited(true), 6000);
    return () => clearTimeout(t);
  }, [halt]);
  const skipWord = () => {
    const h = haltRef.current; if (!h) return;
    frozen.current[h.k] = { ref: ref[h.k], status: 'wrong', heard: lastWords.current[h.k]?.heard };
    base.current = { refStart: h.k + 1, off: hwRef.current.length };
    haltRef.current = null; setHalt(null); setHaltWaited(false); setRev((x) => x + 1);
  };
  // memorising mode: reveal one word he has not revealed yet, preferring a word he got wrong or missed.
  // before he starts there is no result yet, so the range itself is the list and the first word opens.
  const hintWord = () => {
    if (hifzReveal) { setHintNone(true); return; }
    const n = res ? res.words.length : ref.length;
    const st = (i: number) => (res ? res.words[i]?.status : undefined);
    let j = -1;
    for (let i = 0; i < n && j < 0; i++) if (!shown[i] && st(i) !== 'ok' && st(i) !== 'close') j = i;
    for (let i = 0; i < n && j < 0; i++) if (!shown[i]) j = i;
    // nothing left to open: say so instead of pressing a button that does nothing
    if (j < 0) { setHintNone(true); return; }
    setHintNone(false);
    setShown((x) => ({ ...x, [j]: true }));
  };

  // auto-scroll: keep the ayah being recited in view, pause for a few seconds after a manual swipe
  const curIdx = res ? (halt ? halt.k : (() => { let m = -1; res.words.forEach((w, i) => { if (w.status === 'ok' || w.status === 'close') m = i; }); return m; })()) : -1;
  const curAyah = res && curIdx >= 0 ? res.words[curIdx].ref.ayah : 0;
  useEffect(() => {
    if (!rec || !curAyah || Date.now() < pauseUntil.current) return;
    const box = ayahBox.current[curAyah];
    if (!box || box.y === lastScrolled.current) return;
    lastScrolled.current = box.y;
    scrollRef.current?.scrollTo({ y: Math.max(0, cardY.current + 18 + box.y - viewH.current * 0.3), animated: true });
  }, [curAyah, rec]);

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

  const reset = () => { sticky.current = {}; frozen.current = {}; errFired.current = {}; base.current = { refStart: 0, off: 0 }; haltRef.current = null; setHalt(null); setHaltWaited(false); lastScrolled.current = -1; ayahBox.current = {}; setHeard(''); setFixedTxt(''); setRevealed(false); setDone(false); setShown({}); setHifzReveal(false); };

  const lastText = useRef('');
  const lastFixed = useRef('');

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
    // polling re-renders the whole screen and re-runs the alignment, so it only pushes a change when the text really moved
    timer.current = setInterval(() => {
      const p = tarteelPoll();
      if (!p) return;
      if (p.text !== lastText.current || (p.fixed || '') !== lastFixed.current) {
        lastText.current = p.text;
        lastFixed.current = p.fixed || '';
        setHeard(p.text);
        setFixedTxt(p.fixed || '');
      }
      Animated.timing(pulse, { toValue: p.level, duration: 200, easing: Easing.out(Easing.quad), useNativeDriver: true }).start();
      if (!p.rec) stopRec();
    }, 320);
  };

  const stopRec = async () => {
    clearInterval(timer.current);
    if (busy) return;
    setBusy(true); setRec(false); haltRef.current = null; setHalt(null);
    Animated.timing(pulse, { toValue: 0, duration: 200, useNativeDriver: true }).start();
    const t = await tarteelStop();
    setHeard(t); setFixedTxt(t); setDone(true); setBusy(false);
    // a memorising take is a test, so it is the only thing that changes the record
    if (mode === 'hifz') {
      const rr = align(ref, hearWords(t, ref, from === 1), false);
      recordTake({ surah: sn, from, to, at: Date.now(), rows: byAyah(rr).map((r) => ({ ayah: r.ayah, status: r.status, right: r.right, total: r.total })) })
        .then(refreshHifz).catch(() => {});
    }
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
  };

  const openDue = async () => {
    const d = await dueRange();
    if (!d) return;
    setMode('hifz');
    setSel(d.surah, d.from, d.to);
    reset();
    Alert.alert('مراجعة', 'اتظبطت الآيات المستحقة في وضع الحفظ. اضغط الميكروفون واقرأ من غير ما تبص على النص.');
  };

  // hooks must all run before the early returns below, or React throws when the stage changes and the screen goes blank
  useEffect(() => {
    const nRight = res ? scoreOf(res).right : 0;
    if (nRight === 0) prevRight.current = 0;
    if (nRight <= prevRight.current) return;
    prevRight.current = nRight;
    Animated.sequence([
      Animated.timing(matchPulse, { toValue: 1.08, duration: 90, useNativeDriver: true }),
      Animated.timing(matchPulse, { toValue: 1, duration: 150, useNativeDriver: true }),
    ]).start();
  }, [res]);

  const ff = fontReady ? { fontFamily: FONT } : null;

  // ---------- setup / error states ----------
  if (stage !== 'ready') {
    return (
      <ScrollView contentContainerStyle={{ padding: 18, paddingBottom: 150 }}>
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
  // one source of truth for every number on screen: a word counts only when a heard word is behind it
  const sc = res ? scoreOf(res) : null;
  const rows = res ? byAyah(res) : [];
  const conf = res ? confidence(res) : null;
  const nRight = sc ? sc.right : 0;
  const nWrong = sc ? sc.wrong : 0;
  // the mark landing: a quick pulse each time the matched-word count goes up, nothing that delays anything

  const nSpan = res ? res.words.length - (done ? 0 : base.current.refStart) : 0;
  // the span runs from the first word it could place to the last one it reached: words before he started or after he stopped
  // are outside it, and a word it could not check is reported on its own instead of being counted against him
  let scStart = -1, scEnd = 0;
  if (res) res.words.forEach((w, i) => { if (w.status !== 'pending') { if (scStart < 0) scStart = i; scEnd = i + 1; } });
  // words inside the span with no heard word behind them: reported as text, never drawn as a red mark
  const missingRuns: { start: number; end: number; ayah: number; text: string }[] = [];
  if (res) res.words.forEach((w, i) => {
    if (w.status !== 'pending' || i < scStart || i >= scEnd) return;
    const last = missingRuns[missingRuns.length - 1];
    if (last && last.ayah === w.ref.ayah && last.end === i) { last.end = i + 1; last.text += ' ' + w.ref.text; }
    else missingRuns.push({ start: i, end: i + 1, ayah: w.ref.ayah, text: w.ref.text });
  });
  // words said before the chosen range or after it are not mistakes; only extra words in the middle count
  const midExtras = res ? res.extras.filter((e) => !e.repeat && e.before > 0 && e.before < nSpan) : [];
  const outside = res ? res.extras.filter((e) => !e.repeat && (e.before === 0 || e.before >= nSpan)) : [];
  const repeats = res ? res.extras.filter((e) => e.repeat) : [];
  const realExtras = midExtras;
  // one denominator for everything on screen: every word of the chosen range, so a skipped opening ayah lowers the percent the same way it lowers the ayah count
  const rangeWords = res ? res.words.length : 0;
  const pct = sc && rangeWords ? Math.round((sc.right / rangeWords) * 100) : 0;
  // the ayah view is the real result: a whole ayah he did not recite must not hide behind a word percentage
  const aOk = rows.filter((r) => r.status === 'mutqan').length;
  const aRev = rows.filter((r) => r.status === 'review').length;
  const aNone = rows.filter((r) => r.status === 'unread').length;

  // one Text per ayah, every span with the same font size and the same line box: that is what keeps the harakat of one
  // line clear of the next, keeps word spacing normal, and puts the ayah ornament at the end of its own ayah
  const ayahNodes: React.ReactNode[] = [];
  let aStart = 0;
  for (let i = 1; i <= ref.length; i++) {
    const done = i === ref.length || ref[i].ayah !== ref[aStart].ayah;
    if (!done) continue;
    const a = ref[aStart].ayah;
    const spans: React.ReactNode[] = [];
    for (let j = aStart; j < i; j++) {
      const st = statusOf(j);
      let style: any = s.w;
      if (mode === 'hifz') {
        // memorising mode: the text is not on screen. A word appears only when a heard word matches it exactly (st === 'ok'),
        // so the reveal follows what he really said. Near, unsure, wrong and unspoken words stay hidden: showing one would give away the answer.
        // A tap or the reveal button still opens a word on request.
        const open = st === 'ok' || shown[j] || hifzReveal;
        if (!open) style = [s.w, { color: 'transparent', textDecorationLine: 'underline', textDecorationColor: colors.glassBorder }];
        else if (st === 'ok') style = [s.w, { color: colors.primary }];
        else if (st === 'wrong' || st === 'missing' || st === 'close') style = [s.w, { color: st === 'close' ? colors.gold : BAD }];
        else style = [s.w, { color: colors.gold }];
      } else {
        if (st === 'ok') style = [s.w, { color: colors.primary }];
        else if (st === 'close') style = [s.w, { color: colors.gold }];
        else if (st === 'wrong' || st === 'missing') style = [s.w, { color: BAD }];
        else style = [s.w, { color: heardAny ? colors.muted : colors.text }];
      }
      spans.push(
        <Text key={'w' + j} onPress={mode === 'hifz' ? () => setShown((x) => ({ ...x, [j]: !x[j] })) : undefined} style={[style, ff]}>{ref[j].text}{j === i - 1 ? '' : ' '}</Text>,
      );
    }
    // a non-breaking space keeps the ornament on the same line as the last word of its own ayah:
    // a long ayah wraps inside the card, and the ﴿n﴾ never drops onto a line by itself
    spans.push(<Text key={'n' + a} style={[s.mark, ff]}>{'\u00A0'}﴿{toAr(a)}﴾</Text>);
    ayahNodes.push(
      <Text key={'a' + a} style={[s.ayah, ff]} onLayout={(e) => { ayahBox.current[a] = { y: e.nativeEvent.layout.y, h: e.nativeEvent.layout.height }; }}>{spans}</Text>,
    );
    aStart = i;
  }

  const scale = pulse.interpolate({ inputRange: [0, 1], outputRange: [1, 1.5] });
  const glow = pulse.interpolate({ inputRange: [0, 1], outputRange: [0.15, 0.5] });

  return (
    <View style={{ flex: 1 }}>
      <ScrollView ref={scrollRef} contentContainerStyle={{ padding: 16, paddingBottom: 150 }}
        onLayout={(e) => { viewH.current = e.nativeEvent.layout.height; }}
        onScrollBeginDrag={() => { pauseUntil.current = Date.now() + 4000; }}
        scrollEventThrottle={50}>
        <Segmented items={[{ id: 'fix', label: 'تصحيح الكلمات', icon: 'check' }, { id: 'hifz', label: 'وضع الحفظ', icon: 'bookmark' }]} value={mode} onChange={(m) => { setMode(m as any); setShown({}); }} />

        {mode === 'hifz' && (
          <Glass style={{ marginTop: 12, padding: 14 }}>
            <Text style={s.setLbl}>حفظك</Text>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 16, marginTop: 2 }}>
              <Text style={[s.cnt, { color: colors.primary }]}>{toAr(hsum.mutqan)} متقنة</Text>
              <Text style={[s.cnt, { color: colors.gold }]}>{toAr(hsum.review)} مراجعة</Text>
              <Text style={[s.cnt, { color: colors.muted }]}>{toAr(hsum.due)} مستحقة</Text>
            </View>
            {hsum.total === 0 && <Text style={s.hint}>لسه مفيش اختبار محفوظ. اعمل اختبار في وضع الحفظ وهنا هتشوف اللي اتقنته واللي محتاج مراجعة. الآية بتتقن بعد اختبارين نضاف في يومين مختلفين.</Text>}
            {hsum.due > 0 && (
              <TouchableOpacity activeOpacity={0.85} onPress={openDue} style={[s.mini, { backgroundColor: colors.primary, alignSelf: 'flex-start', marginTop: 10 }]}>
                <Text style={s.miniTxt}>راجع المستحق ({toAr(hsum.due)})</Text>
              </TouchableOpacity>
            )}
            {next && next.from <= total && (
              <TouchableOpacity activeOpacity={0.85} onPress={() => { setSel(sn, next.from, next.to); reset(); }} style={[s.mini, { backgroundColor: colors.glassStrong, alignSelf: 'flex-start', marginTop: 8 }]}>
                <Text style={[s.miniTxt, { color: colors.text }]}>ورد جديد: آية {toAr(next.from)}{next.to > next.from ? '–' + toAr(next.to) : ''}</Text>
              </TouchableOpacity>
            )}
          </Glass>
        )}

        <Glass style={{ marginTop: 12, padding: 14 }}>
          <TouchableOpacity activeOpacity={0.8} onPress={() => !rec && setPick(true)} style={s.pickRow}>
            <Icon name="chevL" size={18} color={colors.gold} />
            <Text style={s.pickName}>{surah.name}</Text>
            <Text style={s.pickLbl}>السورة</Text>
          </TouchableOpacity>
          <Stepper label="من آية" value={from} min={1} max={total} fmt={toAr} onChange={(v) => { if (rec) return; setSel(sn, v, Math.min(Math.max(to, v), v + MAX_AYAHS - 1, total)); reset(); }} />
          <Stepper label="إلى آية" value={to} min={from} max={Math.min(total, from + MAX_AYAHS - 1)} fmt={toAr} onChange={(v) => { if (rec) return; setSel(sn, from, v); reset(); }} />
        </Glass>

        <Glass style={{ marginTop: 12, padding: 14 }}>
          <Text style={s.setLbl}>لو غلطت في كلمة</Text>
          <Segmented items={[{ id: 'cont', label: 'كمّل وورّيني في الآخر' }, { id: 'strict', label: 'وقّفني عند الغلط' }]} value={strict ? 'strict' : 'cont'} onChange={(m) => { if (rec) return; const v = m === 'strict'; setStrict(v); saveOpts(v, errSound); }} />
          <View style={s.setRow}>
            <Switch value={errSound} onValueChange={(v) => { setErrSound(v); saveOpts(strict, v); }} trackColor={{ true: colors.primary, false: colors.glass }} />
            <Text style={s.setTxt}>صوت تنبيه هادي عند الكلمة الغلط</Text>
          </View>
          <TouchableOpacity activeOpacity={0.8} onPress={() => !rec && setPickSheikh(true)} style={s.pickRow}>
            <Icon name="chevL" size={18} color={colors.gold} />
            <Text style={s.pickName}>{SHEIKHS.find((x) => x.id === sheikh)?.name}</Text>
            <Text style={s.pickLbl}>الشيخ</Text>
          </TouchableOpacity>
          <View style={[s.setRow, { flexWrap: 'wrap', gap: 8, justifyContent: 'space-between' }]}>
            <TouchableOpacity activeOpacity={0.85} onPress={listen} style={[s.mini, { backgroundColor: colors.primary }]}>
              <Text style={s.miniTxt}>{playing ? 'إيقاف' : bad >= 0 && done ? 'اسمع الآية الصح' : 'اسمع الشيخ'}</Text>
            </TouchableOpacity>
            {saved.total > 0 && saved.have === saved.total && !dlProg ? (
              <>
                <View style={{ flexDirection: 'row', alignItems: 'center', gap: 14 }}><Text style={[s.setTxt, { color: colors.primary }]}>محمّلة ✓ أوفلاين</Text><TouchableOpacity onPress={askDelete} hitSlop={{ top: 10, bottom: 10, left: 10, right: 10 }}><Text style={s.delTxt}>مسح</Text></TouchableOpacity></View>
              </>
            ) : (
              <TouchableOpacity activeOpacity={0.85} onPress={askDownload} style={[s.mini, { backgroundColor: colors.glassStrong }]}>
                <Text style={[s.miniTxt, { color: colors.text }]}>{dlProg ? 'إيقاف ' + toAr(dlProg.done) + '/' + toAr(dlProg.total) : 'تحميل السورة' + (size ? ' (' + mb(size) + ' ميجا)' : '') + (saved.have > 0 ? ' · ' + toAr(saved.have) + '/' + toAr(saved.total) : '')}</Text>
              </TouchableOpacity>
            )}
          </View>
        </Glass>

        <View onLayout={(e) => { cardY.current = e.nativeEvent.layout.y; }}><Glass strong style={{ marginTop: 12, padding: 18 }}>
          {halt && (
            <View style={s.banner}>
              <Text style={s.bannerTxt}>{revealed ? <>الكلمة الصح: <Text style={[{ fontWeight: '700', fontSize: 20 }, ff]}>{ref[halt.k]?.text}</Text></> : 'في كلمة غلط. جرّب تقولها تاني.'}</Text>
              <View style={{ flexDirection: 'row', gap: 8, marginTop: 8 }}>
                {!revealed && <TouchableOpacity onPress={() => setRevealed(true)} style={[s.mini, { backgroundColor: colors.glassStrong }]}><Text style={[s.miniTxt, { color: colors.text }]}>وريني الكلمة</Text></TouchableOpacity>}
                <TouchableOpacity onPress={skipWord} style={[s.mini, { backgroundColor: colors.glassStrong }]}><Text style={[s.miniTxt, { color: colors.text }]}>كمّل</Text></TouchableOpacity>
              </View>
            </View>
          )}
          {mode === 'hifz' && !hifzReveal && !rec && !heardAny ? (
            <View style={s.hiddenBox}>
              <Icon name="bookmark" size={22} color={colors.gold} />
              <Text style={s.hiddenTxt}>{done ? 'خلصت. النتيجة تحت، والنص بيتفتح بزر «ورّيني النص».' : 'النص مخفي. اقرأ من حفظك.'}</Text>
              <Text style={s.hiddenSub}>{toAr(ref.length)} كلمة · {toAr(to - from + 1)} آية</Text>
            </View>
          ) : ayahNodes}
          {isFull(sheikh) && <Text style={s.hint}>صوت الشيخ ده متاح للسورة كاملة، وبيشتغل من أولها.</Text>}
          {mode === 'hifz' && !heardAny && <Text style={s.hint}>النص مخفي. اضغط الميكروفون وابدأ احفظ. تقدر تلمس أي كلمة تظهرها.</Text>}
          {mode === 'fix' && !heardAny && <Text style={s.hint}>اضغط الميكروفون واقرأ الآيات. الكلمة الصح بتخضرّ والغلط بيحمرّ.</Text>}
        </Glass></View>

        {(rec || heardAny) && (
          <Glass style={{ marginTop: 12, padding: 12 }}>
            <Animated.Text style={[s.live, { transform: [{ scale: matchPulse }] }]}>
              {rec
                ? nRight > 0 ? 'اتطابق ' + toAr(nRight) + ' كلمة لحد دلوقتي' : 'بنسمعك… ابدأ القراءة'
                : 'خلصت. النتيجة تحت.'}
            </Animated.Text>
          </Glass>
        )}

        {res && heardAny && (
          <Animated.View style={{ opacity: resAnim, transform: [{ translateY: resAnim.interpolate({ inputRange: [0, 1], outputRange: [10, 0] }) }] }}>
          <Glass style={{ marginTop: 12, padding: 14 }}>
            {done && conf && conf.level === 'low' && (
              <Text style={[s.line, { color: colors.gold }]}>الصوت ما وصلش واضح، فمش هنحسبلك نتيجة على التيك ده. قرّب من الميكروفون واقرأ بصوت أعلى وجرّب تاني.</Text>
            )}
            {done && conf && conf.level !== 'low' && sc && (
              <>
                <Text style={s.cheer}>{aNone === 0 && aRev === 0 ? 'ما شاء الله، النطاق كله متقن' : aNone > 0 ? 'فيه ' + toAr(aNone) + ' آية ما اتقرأتش' : 'فيه ' + toAr(aRev) + ' آية محتاجة مراجعة'}</Text>
                <Text style={s.score}>{toAr(aOk)} من {toAr(rows.length)} آية متقنة</Text>
                <Text style={s.scoreSub2}>{toAr(pct)}٪ من الكلمات ({toAr(sc.right)} صح من {toAr(rangeWords)} كلمة في النطاق)</Text>
                {conf && <Text style={[s.line, { color: colors.muted, fontSize: 12 }]}>سمعنا {toAr(conf.heard)} كلمة وربطنا {toAr(conf.mapped)} بالنص.</Text>}
                {sc.close > 0 && <Text style={s.line}>و{toAr(sc.close)} كلمة قريبة، مش محسوبة صح.</Text>}
                {sc.unverified > 0 && <Text style={s.line}>و{toAr(sc.unverified)} كلمة مقدرناش نتأكد منها، ما اتحسبتش لا صح ولا غلط.</Text>}
                <View style={s.ayahRows}>
                  {rows.map((row, ri) => (
                    <Animated.View key={'a' + row.ayah} style={[s.ayahRow, { opacity: resAnim.interpolate({ inputRange: [Math.min(0.6, ri * 0.07), Math.min(0.95, ri * 0.07 + 0.35)], outputRange: [0, 1], extrapolate: 'clamp' }) }]}>
                      <Text style={[s.ayahTag, { color: row.status === 'mutqan' ? colors.primary : row.status === 'review' ? BAD : colors.muted }]}>{row.status === 'mutqan' ? 'متقنة' : row.status === 'review' ? 'مراجعة' : 'ما اتقرأتش'}</Text>
                      <Text style={s.ayahTxt}>آية {toAr(row.ayah)}{row.status === 'review' ? ' · ' + toAr(row.right) + '/' + toAr(row.total) : ''}</Text>
                    </Animated.View>
                  ))}
                </View>
              </>
            )}
            {done && mode === 'hifz' && !hifzReveal && (
              <TouchableOpacity activeOpacity={0.85} onPress={() => setHifzReveal(true)} style={[s.mini, { backgroundColor: colors.primary, alignSelf: 'flex-start', marginTop: 12 }]}>
                <Text style={s.miniTxt}>ورّيني النص</Text>
              </TouchableOpacity>
            )}
            {done && scEnd > 0 && scEnd < ref.length && (
              <Text style={s.line}>وقفت عند الآية <Text style={[s.lineW, ff]}>{toAr(ref[scEnd - 1].ayah)}</Text> من {toAr(to)}</Text>
            )}
            {mode === 'hifz' && bad >= 0 && (
              <Text style={s.line}>{shown[bad] ? <>وقفت عند كلمة: <Text style={[s.lineW, ff]}>{ref[bad].text}</Text></> : 'وقفت عند كلمة مخفية. اضغط تلميح لو عايز تشوفها.'}</Text>
            )}
            {mode === 'fix' && res.words.map((w, i) => (w.status === 'wrong' ? (
              <Text key={'w' + i} style={s.line}>قلت <Text style={[s.lineW, { color: colors.gold }]}>{w.heard}</Text> والصح <Text style={[s.lineW, ff]}>{w.ref.text}</Text></Text>
            ) : null))}
            {mode === 'fix' && missingRuns.map((r) => (
              <Text key={'m' + r.start} style={s.line}>مسمعناش <Text style={[s.lineW, ff]}>{r.text}</Text> (آية {toAr(r.ayah)})</Text>
            ))}
            {mode === 'fix' && done && missingRuns.length > 0 && (
              <Text style={s.note}>لو قريت الكلام ده، جرّب تقرأ بصوت أعلى أو أقرب من الميكروفون.</Text>
            )}
            {mode === 'fix' && realExtras.map((e, i) => (
              <Text key={'x' + i} style={s.line}>سمعنا كلمة زيادة: <Text style={[s.lineW, { color: colors.gold }]}>{e.heard}</Text></Text>
            ))}
            {repeats.length > 0 && <Text style={s.line}>كرّرت جزء من الآيات، وده مش محسوب غلط ولا بيأثر على النتيجة.</Text>}
            {outside.length > 0 && <Text style={s.line}>قلت كلمات برّه الآيات المختارة، وما اتحسبتش في النتيجة.</Text>}
            {done && mode === 'fix' && (sc ? sc.wrong : 0) + realExtras.length === 0 && (
              <Text style={s.line}>{scEnd >= ref.length ? 'ما لقيناش أخطاء. ما شاء الله.' : 'ما لقيناش أخطاء في اللي قريته.'}</Text>
            )}
            {done && ref.some((w) => w.text.indexOf('\u0670') >= 0) && <Text style={s.note}>المدود (زي مالك والصراط) ما اتحققتش، الحروف بس.</Text>}
            <Text style={s.fine}>التعرّف الآلي مش معصوم ويمكن يغلط في السمع، خصوصًا مع الضوضاء. ده مساعد للمراجعة، مش بديل للمعلّم، وما بيحكمش على أحكام التجويد.</Text>
          </Glass>
          </Animated.View>
        )}
      </ScrollView>

      <View style={s.micWrap}>
        {mode === 'hifz' && (
          <View style={s.hifzBar}>
            <TouchableOpacity activeOpacity={0.85} style={[s.mini, { backgroundColor: colors.glassStrong }]} onPress={() => { setShown({}); setHintNone(false); }}><Text style={[s.miniTxt, { color: colors.text }]}>إخفاء الكل</Text></TouchableOpacity>
            <TouchableOpacity activeOpacity={0.85} disabled={hintNone} style={[s.mini, { backgroundColor: colors.glassStrong, opacity: hintNone ? 0.45 : 1 }]} onPress={hintWord}><Text style={[s.miniTxt, { color: colors.text }]}>{hintNone ? 'كله ظاهر' : 'تلميح'}</Text></TouchableOpacity>
            <View style={{ flex: 1 }} />
            <Text style={[s.cnt, { color: colors.primary }]}>{toAr(nRight)} ✓</Text>
            {done && <Text style={[s.cnt, { color: BAD }]}>{toAr(nWrong)} ✗</Text>}
          </View>
        )}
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

      <Modal visible={pickSheikh} transparent animationType="fade" onRequestClose={() => setPickSheikh(false)}>
        <View style={s.modalBg}>
          <Glass strong style={s.modal}>
            <FlatList data={SHEIKHS} keyExtractor={(x) => x.id} renderItem={({ item }) => (
              <TouchableOpacity style={s.srow} onPress={() => { setSheikhId(item.id); setSheikh(item.id); setPickSheikh(false); }}>
                <Text style={[s.sname, item.id === sheikh && { color: colors.primary }]}>{item.name}</Text>
              </TouchableOpacity>
            )} />
          </Glass>
          <TouchableOpacity onPress={() => setPickSheikh(false)} style={s.close}><Text style={{ color: colors.text }}>إغلاق</Text></TouchableOpacity>
        </View>
      </Modal>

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
  // width 100% + flexShrink 1 bind the ayah to the card's content width so a long ayah wraps inside it instead of running past the edge
  ayah: { width: '100%', flexShrink: 1, fontSize: 28, lineHeight: 66, textAlign: 'right', writingDirection: 'rtl', color: colors.text, marginBottom: 6 },
  w: { fontSize: 28, lineHeight: 66 },
  mark: { color: colors.gold, fontSize: 20, lineHeight: 66 },
  live: { color: colors.muted, fontSize: 14, textAlign: 'right', lineHeight: 22 },
  hint: { color: colors.muted, textAlign: 'center', fontSize: 12.5, marginTop: 10, lineHeight: 19 },
  cheer: { color: colors.primary, fontSize: 16, fontWeight: '600', textAlign: 'right', marginBottom: 6 },
  score: { color: colors.gold, fontSize: 22, fontWeight: '700', textAlign: 'right' },
  scoreSub: { color: colors.muted, fontSize: 13, fontWeight: '400' },
  scoreSub2: { color: colors.muted, fontSize: 13.5, textAlign: 'right', marginTop: 2 },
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
  hifzBar: { flexDirection: 'row', alignItems: 'center', gap: 8, marginBottom: 8 },
  cnt: { fontSize: 15, fontWeight: '700' },
  setLbl: { color: colors.muted, fontSize: 12.5, textAlign: 'right', marginBottom: 6 },
  setRow: { flexDirection: 'row', alignItems: 'center', marginTop: 10 },
  setTxt: { color: colors.text, fontSize: 13.5, flex: 0 },
  mini: { paddingHorizontal: 14, paddingVertical: 8, borderRadius: 18 },
  miniTxt: { color: '#0B1512', fontSize: 13, fontWeight: '700' },
  delTxt: { color: BAD, fontSize: 13 },
  banner: { backgroundColor: colors.glass, borderRadius: 12, padding: 10, marginBottom: 10, borderWidth: 1, borderColor: colors.gold + '66' },
  hiddenBox: { alignItems: 'center', paddingVertical: 28, gap: 8 },
  hiddenTxt: { color: colors.text, fontSize: 15, textAlign: 'center', lineHeight: 24 },
  hiddenSub: { color: colors.muted, fontSize: 12.5 },
  ayahRows: { marginTop: 12, gap: 6 },
  ayahRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', paddingVertical: 6, paddingHorizontal: 10, borderRadius: 10, backgroundColor: colors.glass },
  ayahTag: { fontSize: 12.5, fontWeight: '700' },
  ayahTxt: { color: colors.text, fontSize: 14.5 },
  bannerTxt: { color: colors.text, fontSize: 14.5, textAlign: 'right', lineHeight: 24 },
  close: { alignSelf: 'center', marginTop: 12, paddingHorizontal: 26, paddingVertical: 10, borderRadius: 22, backgroundColor: colors.glassStrong },
}));
