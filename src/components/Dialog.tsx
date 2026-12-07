import React, { useEffect, useState } from 'react';
import { Modal, View, Text, TouchableOpacity, StyleSheet, ScrollView } from 'react-native';
import { colors } from '../theme';
import { Icon, IconName } from './Icon';

export type DialogButton = { text: string; style?: 'primary' | 'ghost' | 'danger'; onPress?: () => void };
export type DialogOptions = { title: string; body?: string; icon?: IconName; buttons?: DialogButton[] };

let pending: DialogOptions | null = null;
const listeners = new Set<(o: DialogOptions | null) => void>();

export function showDialog(o: DialogOptions) {
  pending = o;
  listeners.forEach((l) => l(o));
}

export function hideDialog() {
  pending = null;
  listeners.forEach((l) => l(null));
}

/** Mount once near the app root. Renders every in-app dialog in the app's own style. */
export function DialogHost() {
  const [opts, setOpts] = useState<DialogOptions | null>(pending);

  useEffect(() => {
    const l = (o: DialogOptions | null) => setOpts(o);
    listeners.add(l);
    return () => { listeners.delete(l); };
  }, []);

  const buttons = opts?.buttons && opts.buttons.length ? opts.buttons : [{ text: 'حسنًا', style: 'primary' as const }];
  const close = (b: DialogButton) => { hideDialog(); setTimeout(() => b.onPress && b.onPress(), 120); };

  return (
    <Modal visible={!!opts} transparent animationType="fade" statusBarTranslucent onRequestClose={hideDialog}>
      <View style={s.backdrop}>
        <TouchableOpacity style={StyleSheet.absoluteFill} activeOpacity={1} onPress={hideDialog} />
        {!!opts && (
          <View style={s.card}>
            {!!opts.icon && (
              <View style={s.iconWrap}>
                <Icon name={opts.icon} size={24} color={colors.gold} />
              </View>
            )}
            <Text style={s.title} maxFontSizeMultiplier={1.2}>{opts.title}</Text>
            {!!opts.body && (
              <ScrollView style={{ maxHeight: 240 }} contentContainerStyle={{ paddingVertical: 2 }}>
                <Text style={s.body} maxFontSizeMultiplier={1.2}>{opts.body}</Text>
              </ScrollView>
            )}
            <View style={s.btns}>
              {buttons.map((b, i) => (
                <TouchableOpacity key={i} activeOpacity={0.85} onPress={() => close(b)}
                  style={[
                    s.btn,
                    b.style === 'primary' ? s.btnPrimary : b.style === 'danger' ? s.btnDanger : s.btnGhost,
                    buttons.length > 1 && i > 0 && { marginTop: 8 },
                  ]}>
                  <Text style={[s.btnTxt, b.style === 'primary' && { color: '#05221C', fontWeight: '700' }, b.style === 'danger' && { color: '#FFB4B4' }]}
                    maxFontSizeMultiplier={1.2}>{b.text}</Text>
                </TouchableOpacity>
              ))}
            </View>
          </View>
        )}
      </View>
    </Modal>
  );
}

const s = StyleSheet.create({
  backdrop: { flex: 1, backgroundColor: 'rgba(4,7,9,0.62)', alignItems: 'center', justifyContent: 'center', paddingHorizontal: 24 },
  card: {
    width: '100%', maxWidth: 380, borderRadius: 26, paddingHorizontal: 20, paddingTop: 22, paddingBottom: 16,
    backgroundColor: colors.tabBg, borderWidth: 1, borderColor: colors.glassBorder,
  },
  iconWrap: {
    width: 52, height: 52, borderRadius: 26, alignSelf: 'center', alignItems: 'center', justifyContent: 'center',
    backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, marginBottom: 14,
  },
  title: { color: colors.text, fontSize: 18, fontWeight: '700', textAlign: 'center', writingDirection: 'rtl' },
  body: {
    color: colors.muted, fontSize: 14.5, lineHeight: 24, textAlign: 'center', writingDirection: 'rtl',
    marginTop: 10, paddingHorizontal: 2,
  },
  btns: { marginTop: 20 },
  btn: { height: 50, borderRadius: 16, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 14 },
  btnPrimary: { backgroundColor: colors.primary },
  btnDanger: { backgroundColor: 'rgba(255,90,90,0.16)', borderWidth: 1, borderColor: 'rgba(255,120,120,0.45)' },
  btnGhost: { backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  btnTxt: { color: colors.text, fontSize: 15.5, textAlign: 'center' },
});
