import React, { useEffect, useRef, useState } from 'react';
import { View, Text, Modal, TouchableOpacity, StyleSheet, ActivityIndicator } from 'react-native';
import ViewShot from 'react-native-view-shot';
import * as Sharing from 'expo-sharing';
import { LinearGradient } from 'expo-linear-gradient';
import * as Font from 'expo-font';
import Svg, { Defs, RadialGradient, Stop, Rect } from 'react-native-svg';
import { Icon } from './Icon';
import { showDialog } from './Dialog';
import { colors, lazyStyles } from '../theme';

const FONT = 'AmiriQuran';
const CARD_W = 320;

const MODES: { id: 'gold' | 'threads' | 'light' | 'night'; label: string }[] = [
  { id: 'gold', label: 'ذهبي' }, { id: 'threads', label: 'ثريدز' }, { id: 'light', label: 'فاتح' }, { id: 'night', label: 'ليلي' },
];

type Props = { visible: boolean; onClose: () => void; text: string; refText: string };

/** A shareable, story-sized ayah card rendered on the device and sent to Android's share sheet. */
export function AyahShare({ visible, onClose, text, refText }: Props) {
  const shot = useRef<any>(null);
  const [busy, setBusy] = useState(false);
  const [square, setSquare] = useState(false);
  const [fontOk, setFontOk] = useState(false);
  const [mode, setMode] = useState<'gold' | 'threads' | 'light' | 'night'>('gold');
  const words = text.split(' ');
  const k = Math.min(4, Math.max(2, Math.floor(words.length / 3)));
  const hl = [words.slice(0, k).join(' '), ' ' + words.slice(k).join(' ')];

  useEffect(() => {
    (async () => {
      try { await Font.loadAsync({ [FONT]: require('../../assets/fonts/AmiriQuran.ttf') }); setFontOk(true); } catch {}
    })();
  }, []);

  const share = async () => {
    try {
      setBusy(true);
      const uri = await shot.current?.capture?.();
      if (!uri) throw new Error('capture failed');
      if (await Sharing.isAvailableAsync()) {
        await Sharing.shareAsync(uri, { mimeType: 'image/png', dialogTitle: 'شارك آية اليوم' });
      } else {
        showDialog({ title: 'المشاركة غير متاحة', body: 'جهازك مايدعمش المشاركة من التطبيق.', icon: 'info' });
      }
    } catch {
      showDialog({ title: 'تعذّر تجهيز الصورة', body: 'جرّب تاني بعد لحظة.', icon: 'info' });
    } finally {
      setBusy(false);
    }
  };

  const H = square ? CARD_W : Math.round(CARD_W * 16 / 9);
  const size = square ? 21 : 24;

  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={onClose}>
      <View style={s.root}>
        <View style={s.topBar}>
          <TouchableOpacity onPress={onClose} style={s.round} hitSlop={10}>
            <Icon name="close" size={16} color={colors.text} />
          </TouchableOpacity>
          <Text style={s.head}>آية اليوم</Text>
          <TouchableOpacity onPress={() => setSquare(!square)} style={s.round} hitSlop={10}>
            <Icon name="grid" size={15} color={square ? colors.gold : colors.text} />
          </TouchableOpacity>
        </View>

        <ViewShot ref={shot} options={{ format: 'png', quality: 1, result: 'tmpfile' }}>
          {mode === 'gold' ? (
          <View style={{ width: CARD_W, height: H }}>
    <LinearGradient colors={['#0B2B3A', '#0F1D3A', '#10152E']} start={{ x: 0, y: 0 }} end={{ x: 1, y: 1 }} style={StyleSheet.absoluteFill} />
    <Svg width={CARD_W} height={H} style={StyleSheet.absoluteFill}>
      <Defs>
        <RadialGradient id="a1" cx="50%" cy="30%" r="60%">
          <Stop offset="0" stopColor={colors.gold} stopOpacity={0.18} />
          <Stop offset="1" stopColor={colors.gold} stopOpacity={0} />
        </RadialGradient>
      </Defs>
      <Rect x={0} y={0} width={CARD_W} height={H} fill="url(#a1)" />
    </Svg>

    <View style={s.frame}>
      <View style={s.frameInner}>
        <Text style={s.orn}>۞</Text>
        <View style={s.body}>
          <Text
            style={[s.ayah, { fontSize: size, lineHeight: Math.round(size * 2.05) }, fontOk && { fontFamily: FONT }]}
            numberOfLines={square ? 6 : 9}
            adjustsFontSizeToFit>
            {text}
          </Text>
          <View style={s.divider} />
          <Text style={s.ref}>{refText}</Text>
        </View>
        <View style={s.foot}>
          <Icon name="mosque" size={13} color={colors.gold} />
          <Text style={s.footTxt}>بصيرة</Text>
        </View>
      </View>
    </View>
  </View>
          ) : mode === 'threads' ? (
            <View style={{ width: CARD_W, height: H, backgroundColor: '#101010', justifyContent: 'center', padding: 16 }}>
              <View style={{ flexDirection: 'row-reverse', alignItems: 'center', gap: 10, marginBottom: 12 }}>
                <View style={s.av}><Icon name="moon" size={18} color={colors.gold} /></View>
                <Text style={s.thUser}>baseera.app</Text>
                <Text style={s.thTime}>آية اليوم</Text>
              </View>
              <View style={s.whiteCard}>
                <View style={{ flexDirection: 'row-reverse', alignItems: 'center', gap: 8, marginBottom: 10 }}>
                  <View style={[s.av, { width: 26, height: 26, borderRadius: 13, backgroundColor: '#111', borderColor: '#111' }]}><Icon name="moon" size={13} color={colors.gold} /></View>
                  <Text style={{ color: '#111', fontSize: 14, fontWeight: '700' }}>baseera</Text>
                </View>
                <Text style={[{ color: '#111', textAlign: 'right', writingDirection: 'rtl', fontSize: square ? 17 : 20, lineHeight: square ? 32 : 38 }, fontOk && { fontFamily: FONT }]} numberOfLines={square ? 7 : 11}>
                  <Text style={{ backgroundColor: '#FFE45C' }}>{hl[0]}</Text>{hl[1]}
                </Text>
                <Text style={{ color: '#6a6a6a', fontSize: 12.5, textAlign: 'right', marginTop: 10 }}>{refText}</Text>
              </View>
            </View>
          ) : mode === 'light' ? (
            <View style={{ width: CARD_W, height: H, backgroundColor: '#FFFFFF', padding: 14 }}>
              <View style={{ flex: 1, borderRadius: 24, borderWidth: 1, borderColor: '#E6E1D3', padding: 22, alignItems: 'center', justifyContent: 'space-between' }}>
                <Text style={{ color: '#B8892B', fontSize: 20 }}>۞</Text>
                <View style={{ alignItems: 'center' }}>
                  <Text style={[{ color: '#14231F', textAlign: 'center', writingDirection: 'rtl', fontSize: size, lineHeight: Math.round(size * 2.05) }, fontOk && { fontFamily: FONT }]} numberOfLines={square ? 6 : 9} adjustsFontSizeToFit>
                    <Text style={{ backgroundColor: '#FFF1A8' }}>{hl[0]}</Text>{hl[1]}
                  </Text>
                  <View style={{ width: 54, height: 1, backgroundColor: '#B8892B', marginTop: 18, marginBottom: 12 }} />
                  <Text style={{ color: '#7A6A3E', fontSize: 13 }}>{refText}</Text>
                </View>
                <Text style={{ color: '#9A9482', fontSize: 11, letterSpacing: 1 }}>بصيرة</Text>
              </View>
            </View>
          ) : (
            <View style={{ width: CARD_W, height: H, backgroundColor: '#000', justifyContent: 'center', padding: 22 }}>
              <View style={{ flexDirection: 'row-reverse', gap: 12 }}>
                <View style={{ alignItems: 'center' }}>
                  <View style={s.av}><Icon name="moon" size={18} color={colors.gold} /></View>
                  <View style={{ flex: 1, width: 2, backgroundColor: '#333', marginTop: 8 }} />
                </View>
                <View style={{ flex: 1 }}>
                  <Text style={s.thUser}>baseera.app</Text>
                  <Text style={[{ color: '#F3F3F3', textAlign: 'right', writingDirection: 'rtl', fontSize: square ? 17 : 21, lineHeight: square ? 31 : 38, marginTop: 8 }, fontOk && { fontFamily: FONT }]} numberOfLines={square ? 7 : 12}>{text}</Text>
                  <Text style={{ color: '#8a8a8a', fontSize: 13, textAlign: 'right', marginTop: 10 }}>{refText}</Text>
                </View>
              </View>
            </View>
          )}
        </ViewShot>
        <View style={{ flexDirection: 'row-reverse', gap: 8, marginTop: 14 }}>
          {MODES.map((m) => (
            <TouchableOpacity key={m.id} onPress={() => setMode(m.id)} activeOpacity={0.8}
              style={{ paddingHorizontal: 14, paddingVertical: 7, borderRadius: 14, borderWidth: 1, borderColor: mode === m.id ? colors.gold : 'rgba(255,255,255,0.18)', backgroundColor: mode === m.id ? 'rgba(255,212,121,0.14)' : 'transparent' }}>
              <Text style={{ color: mode === m.id ? colors.gold : colors.muted, fontSize: 13 }}>{m.label}</Text>
            </TouchableOpacity>
          ))}
        </View>

        <TouchableOpacity style={s.shareBtn} activeOpacity={0.85} onPress={share} disabled={busy}>
          {busy ? <ActivityIndicator color={colors.bgTop} /> : (
            <>
              <Icon name="arrowUpRight" size={17} color={colors.bgTop} />
              <Text style={s.shareTxt}>شارك الآية</Text>
            </>
          )}
        </TouchableOpacity>
        <Text style={s.note}>تنفع ستوري واتساب وإنستجرام · بتتجهّز على الجهاز من غير نت</Text>
      </View>
    </Modal>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  root: { flex: 1, backgroundColor: 'rgba(4,8,10,0.96)', alignItems: 'center', justifyContent: 'center', padding: 18 },
  topBar: { position: 'absolute', top: 46, left: 18, right: 18, flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between' },
  head: { color: colors.text, fontSize: 16, fontWeight: '600' },
  round: { width: 38, height: 38, borderRadius: 19, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  av: { width: 38, height: 38, borderRadius: 19, borderWidth: 1, borderColor: 'rgba(255,212,121,0.5)', backgroundColor: 'rgba(255,255,255,0.06)', alignItems: 'center', justifyContent: 'center' },
  thUser: { color: '#F3F3F3', fontSize: 15, fontWeight: '700', textAlign: 'right' },
  thTime: { color: '#7d7d7d', fontSize: 14 },
  whiteCard: { backgroundColor: '#fff', borderRadius: 22, padding: 16 },
  frame: { flex: 1, margin: 10, borderRadius: 26, borderWidth: 1, borderColor: 'rgba(255,212,121,0.55)', padding: 7 },
  frameInner: { flex: 1, borderRadius: 20, borderWidth: 1, borderColor: 'rgba(255,212,121,0.22)', padding: 18, alignItems: 'center', justifyContent: 'space-between' },
  orn: { color: colors.gold, fontSize: 20, opacity: 0.85 },
  body: { flex: 1, justifyContent: 'center', alignItems: 'center', paddingHorizontal: 4 },
  ayah: { color: '#F7F5EC', textAlign: 'center', writingDirection: 'rtl' },
  divider: { width: 54, height: 1, backgroundColor: 'rgba(255,212,121,0.5)', marginTop: 18, marginBottom: 12 },
  ref: { color: colors.gold, fontSize: 13, textAlign: 'center' },
  foot: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6 },
  footTxt: { color: 'rgba(255,212,121,0.75)', fontSize: 11, letterSpacing: 1 },
  shareBtn: { marginTop: 18, backgroundColor: colors.gold, borderRadius: 18, paddingVertical: 14, paddingHorizontal: 30, flexDirection: 'row-reverse', alignItems: 'center', gap: 8 },
  shareTxt: { color: colors.bgTop, fontSize: 15.5, fontWeight: '700' },
  note: { color: colors.muted, fontSize: 11, marginTop: 10, textAlign: 'center' },
}));
