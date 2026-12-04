import React, { useEffect, useRef, useState } from 'react';
import { View, Text, Modal, TouchableOpacity, StyleSheet, ActivityIndicator } from 'react-native';
import ViewShot from 'react-native-view-shot';
import * as Sharing from 'expo-sharing';
import * as FileSystem from 'expo-file-system/legacy';
import { LinearGradient } from 'expo-linear-gradient';
import * as Font from 'expo-font';
import * as Haptics from 'expo-haptics';
import Svg, { Defs, RadialGradient, Stop, Rect } from 'react-native-svg';
import { Icon } from './Icon';
import { showDialog } from './Dialog';
import { colors, lazyStyles } from '../theme';
import { storyAudio } from '../storyAudio';
import { storyVideo } from '../native';

const FONT = 'AmiriQuran';
const W = 250;               // preview width; the captured file is 1080x1920
const H = Math.round(W * 16 / 9);

type Surah = { n: number; name: string; ayahs: string[] };
type Props = {
  visible: boolean;
  onClose: () => void;
  surah: Surah;
  reciter: string;
  reciterId: string;
  startAyah?: number;
};

const toAr = (n: number) => n.toLocaleString('ar-EG');
const AYAH_MARK = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
const arNum = (n: number) => String(n).split('').map((d) => AYAH_MARK[Number(d)]).join('');

/** Story-sized ayah card for the player: pick the ayahs and the on-screen time, then share it to WhatsApp/Instagram. */
export function StoryShare({ visible, onClose, surah, reciter, reciterId, startAyah = 1 }: Props) {
  const shot = useRef<any>(null);
  const [from, setFrom] = useState(startAyah);
  const [to, setTo] = useState(startAyah);
  const [busy, setBusy] = useState(false);
  const [fontOk, setFontOk] = useState(false);
  const [showNum, setShowNum] = useState(true);
  const [dur, setDur] = useState(15);   // 0 = the whole selected ayahs

  useEffect(() => {
    if (!visible) return;
    const s = Math.min(Math.max(1, startAyah), surah.ayahs.length);
    setFrom(s);
    setTo(s);
  }, [visible, startAyah, surah.n]);

  useEffect(() => {
    (async () => {
      try { await Font.loadAsync({ [FONT]: require('../../assets/fonts/AmiriQuran.ttf') }); setFontOk(true); } catch {}
    })();
  }, []);

  const total = surah.ayahs.length;
  const a = Math.min(from, to);
  const b = Math.max(from, to);
  const picked: number[] = [];
  for (let i = a; i <= b && picked.length < 5; i++) picked.push(i);
  const body = picked
    .map((i) => (showNum ? surah.ayahs[i - 1] + ' ﴿' + arNum(i) + '﴾' : surah.ayahs[i - 1]))
    .join(' ');
  const rangeTxt = picked.length === 1
    ? 'سورة ' + surah.name + ' · الآية ' + toAr(picked[0])
    : 'سورة ' + surah.name + ' · الآيات ' + toAr(a) + '–' + toAr(b);
  const chars = body.length;
  const size = chars > 420 ? 13 : chars > 300 ? 15 : chars > 190 ? 17.5 : chars > 110 ? 20 : 23;

  const stepFrom = (d: number) => {
    Haptics.selectionAsync();
    setFrom((v) => Math.min(to, Math.max(1, v + d)));
  };
  const stepTo = (d: number) => {
    Haptics.selectionAsync();
    setTo((v) => Math.min(total, Math.max(from, v + d)));
  };

  const share = async () => {
    if (busy) return;
    try {
      setBusy(true);
      const uri = await shot.current?.capture?.();
      if (!uri) throw new Error('capture');
      const audio = await storyAudio(reciterId, surah.n, a, b);
      if (!audio) {
        showDialog({ title: 'محتاج نت مرة واحدة', body: 'صوت الشيخ بيتنزّل مرة واحدة عشان يتعمل الفيديو. اتأكد من النت وجرّب تاني.', icon: 'info' });
        return;
      }
      const out = (FileSystem.cacheDirectory || '') + 'baseera-story-' + Date.now() + '.mp4';
      const r = await storyVideo(uri, audio, dur * 1000, out);
      if (!r || r.indexOf('ERR') === 0) {
        showDialog({ title: 'تعذّر تجهيز الفيديو', body: 'جرّب تاني، أو اختار آية واحدة بس.', icon: 'info' });
        return;
      }
      if (await Sharing.isAvailableAsync()) {
        await Sharing.shareAsync(r, { mimeType: 'video/mp4', dialogTitle: 'مشاركة استوري · بصيرة' });
      } else {
        showDialog({ title: 'المشاركة غير متاحة', body: 'جهازك مايدعمش المشاركة من التطبيق.', icon: 'info' });
      }
    } catch {
      showDialog({ title: 'تعذّر تجهيز الفيديو', body: 'جرّب تاني بعد لحظة.', icon: 'info' });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={onClose}>
      <View style={s.root}>
        <View style={s.topBar}>
          <TouchableOpacity onPress={onClose} style={s.round} hitSlop={10}>
            <Icon name="close" size={16} color={colors.text} />
          </TouchableOpacity>
          <Text style={s.head}>مشاركة استوري</Text>
          <View style={{ width: 38 }} />
        </View>

        <ViewShot ref={shot} options={{ format: 'png', quality: 1, result: 'tmpfile', width: 1080, height: 1920 }}>
          <View style={{ width: W, height: H }}>
            <LinearGradient colors={['#0B2B3A', '#0F1D3A', '#10152E']} start={{ x: 0, y: 0 }} end={{ x: 1, y: 1 }} style={StyleSheet.absoluteFill} />
            <Svg width={W} height={H} style={StyleSheet.absoluteFill}>
              <Defs>
                <RadialGradient id="st1" cx="50%" cy="28%" r="62%">
                  <Stop offset="0" stopColor={colors.gold} stopOpacity={0.2} />
                  <Stop offset="1" stopColor={colors.gold} stopOpacity={0} />
                </RadialGradient>
              </Defs>
              <Rect x={0} y={0} width={W} height={H} fill="url(#st1)" />
            </Svg>

            <View style={s.frame}>
              <View style={s.frameInner}>
                <Text style={s.orn}>۞</Text>
                <View style={s.body}>
                  <Text
                    style={[s.ayah, { fontSize: size, lineHeight: Math.round(size * 2.05) }, fontOk && { fontFamily: FONT }]}
                    adjustsFontSizeToFit
                    numberOfLines={12}>
                    {body}
                  </Text>
                </View>
                <View style={s.divider} />
                <Text style={s.ref}>{rangeTxt}</Text>
                <Text style={s.rec}>بصوت {reciter}</Text>
                <View style={s.foot}>
                  <Icon name="mosque" size={13} color={colors.gold} />
                  <Text style={s.footTxt}>بصيرة</Text>
                </View>
              </View>
            </View>
          </View>
        </ViewShot>

        <View style={s.pickers}>
          <View style={s.pickRow}>
            <Text style={s.pickLbl}>من آية</Text>
            <TouchableOpacity onPress={() => stepFrom(-1)} style={s.step} hitSlop={8}><Text style={s.stepTxt}>−</Text></TouchableOpacity>
            <Text style={s.pickVal}>{toAr(from)}</Text>
            <TouchableOpacity onPress={() => stepFrom(1)} style={s.step} hitSlop={8}><Text style={s.stepTxt}>+</Text></TouchableOpacity>
          </View>
          <View style={s.pickRow}>
            <Text style={s.pickLbl}>إلى آية</Text>
            <TouchableOpacity onPress={() => stepTo(-1)} style={s.step} hitSlop={8}><Text style={s.stepTxt}>−</Text></TouchableOpacity>
            <Text style={s.pickVal}>{toAr(to)}</Text>
            <TouchableOpacity onPress={() => stepTo(1)} style={s.step} hitSlop={8}><Text style={s.stepTxt}>+</Text></TouchableOpacity>
          </View>
          <View style={s.pickRow}>
            <Text style={s.pickLbl}>مدة الفيديو</Text>
            {[10, 15, 20, 30].map((d) => (
              <TouchableOpacity key={d} onPress={() => { Haptics.selectionAsync(); setDur(d); }} style={[s.chip, dur === d && s.chipOn]}>
                <Text style={[s.chipTxt, dur === d && s.chipTxtOn]}>{toAr(d)} ث</Text>
              </TouchableOpacity>
            ))}
            <TouchableOpacity onPress={() => { Haptics.selectionAsync(); setDur(0); }} style={[s.chip, dur === 0 && s.chipOn]}>
              <Text style={[s.chipTxt, dur === 0 && s.chipTxtOn]}>طول الآيات</Text>
            </TouchableOpacity>
          </View>
          <TouchableOpacity onPress={() => { Haptics.selectionAsync(); setShowNum(!showNum); }} style={[s.pickRow, { justifyContent: 'space-between' }]}>
            <Text style={s.pickLbl}>أرقام الآيات في الصورة</Text>
            <View style={[s.toggle, showNum && s.toggleOn]}><View style={[s.knob, showNum && s.knobOn]} /></View>
          </TouchableOpacity>
        </View>

        <TouchableOpacity style={s.shareBtn} activeOpacity={0.85} onPress={share} disabled={busy}>
          {busy ? <ActivityIndicator color={colors.bgTop} /> : (
            <>
              <Icon name="arrowUpRight" size={17} color={colors.bgTop} />
              <Text style={s.shareTxt}>{busy ? 'بنجهّز الفيديو…' : 'شارك الستوري'}</Text>
            </>
          )}
        </TouchableOpacity>
        <Text style={s.note}>فيديو ٩:١٦ بصوت الشيخ · بيتجهّز على الموبايل · الصوت بيتنزّل مرة واحدة وبيفضل محفوظ</Text>
      </View>
    </Modal>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  root: { flex: 1, backgroundColor: 'rgba(4,8,10,0.96)', alignItems: 'center', justifyContent: 'center', padding: 16 },
  topBar: { position: 'absolute', top: 40, left: 16, right: 16, flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between' },
  head: { color: colors.text, fontSize: 16, fontWeight: '600' },
  round: { width: 38, height: 38, borderRadius: 19, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  frame: { flex: 1, margin: 10, borderRadius: 24, borderWidth: 1, borderColor: 'rgba(255,212,121,0.55)', padding: 6 },
  frameInner: { flex: 1, borderRadius: 19, borderWidth: 1, borderColor: 'rgba(255,212,121,0.22)', padding: 16, alignItems: 'center', justifyContent: 'space-between' },
  orn: { color: colors.gold, fontSize: 18, opacity: 0.85 },
  body: { flexGrow: 1, justifyContent: 'center', alignItems: 'center', paddingVertical: 10 },
  ayah: { color: '#F7F5EC', textAlign: 'center', writingDirection: 'rtl' },
  divider: { width: 50, height: 1, backgroundColor: 'rgba(255,212,121,0.5)', marginBottom: 10 },
  ref: { color: colors.gold, fontSize: 12, textAlign: 'center' },
  rec: { color: 'rgba(247,245,236,0.65)', fontSize: 11, textAlign: 'center', marginTop: 3 },
  foot: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6, marginTop: 8 },
  footTxt: { color: 'rgba(255,212,121,0.8)', fontSize: 11, letterSpacing: 1 },
  pickers: { marginTop: 14, width: '100%', maxWidth: 340, gap: 8 },
  pickRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 8 },
  pickLbl: { color: colors.muted, fontSize: 13, flex: 1, textAlign: 'right' },
  pickVal: { color: colors.gold, fontSize: 15.5, fontWeight: '700', minWidth: 26, textAlign: 'center' },
  step: { width: 30, height: 30, borderRadius: 15, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  stepTxt: { color: colors.text, fontSize: 17, fontWeight: '700', lineHeight: 20 },
  chip: { paddingHorizontal: 12, paddingVertical: 6, borderRadius: 12, borderWidth: 1, borderColor: 'rgba(255,255,255,0.18)' },
  chipOn: { borderColor: colors.gold, backgroundColor: 'rgba(255,212,121,0.14)' },
  chipTxt: { color: colors.muted, fontSize: 12.5 },
  chipTxtOn: { color: colors.gold },
  toggle: { width: 40, height: 22, borderRadius: 11, backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, justifyContent: 'center', paddingHorizontal: 2 },
  toggleOn: { backgroundColor: 'rgba(255,212,121,0.25)', borderColor: colors.gold },
  knob: { width: 16, height: 16, borderRadius: 8, backgroundColor: colors.muted, alignSelf: 'flex-start' },
  knobOn: { backgroundColor: colors.gold, alignSelf: 'flex-end' },
  shareBtn: { marginTop: 16, backgroundColor: colors.gold, borderRadius: 18, paddingVertical: 13, paddingHorizontal: 30, flexDirection: 'row-reverse', alignItems: 'center', gap: 8 },
  shareTxt: { color: colors.bgTop, fontSize: 15.5, fontWeight: '700' },
  note: { color: colors.muted, fontSize: 11, marginTop: 10, textAlign: 'center' },
}));
