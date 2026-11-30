import React, { useRef, useState } from 'react';
import { View, Text, TextInput, StyleSheet, PanResponder, LayoutChangeEvent, TouchableOpacity } from 'react-native';
import { LinearGradient } from 'expo-linear-gradient';
import { colors } from '../theme';

export function hexToHsv(hex: string): [number, number, number] {
  const m = /^#?([0-9a-f]{6})$/i.exec(hex.trim());
  if (!m) return [0, 0, 1];
  const n = parseInt(m[1], 16), r = (n >> 16) / 255, g = ((n >> 8) & 255) / 255, b = (n & 255) / 255;
  const mx = Math.max(r, g, b), mn = Math.min(r, g, b), d = mx - mn;
  let h = 0;
  if (d) { if (mx === r) h = ((g - b) / d) % 6; else if (mx === g) h = (b - r) / d + 2; else h = (r - g) / d + 4; }
  h = (h * 60 + 360) % 360;
  return [h, mx ? d / mx : 0, mx];
}
export function hsvToHex(h: number, s: number, v: number): string {
  const f = (n: number) => { const k = (n + h / 60) % 6; return v - v * s * Math.max(0, Math.min(k, 4 - k, 1)); };
  const x = (n: number) => Math.round(n * 255).toString(16).padStart(2, '0');
  return ('#' + x(f(5)) + x(f(3)) + x(f(1))).toUpperCase();
}

/** Slider track with a draggable thumb. value 0..1. */
export function Slider({ value, onChange, track, thumb }: { value: number; onChange: (v: number) => void; track: string[]; thumb?: string }) {
  const [w, setW] = useState(1);
  const wRef = useRef(1);
  const cb = useRef(onChange); cb.current = onChange;
  const pan = useRef(PanResponder.create({
    onStartShouldSetPanResponder: () => true,
    onMoveShouldSetPanResponder: () => true,
    onPanResponderTerminationRequest: () => false,
    onPanResponderGrant: (e) => cb.current(Math.min(1, Math.max(0, e.nativeEvent.locationX / wRef.current))),
    onPanResponderMove: (e) => cb.current(Math.min(1, Math.max(0, e.nativeEvent.locationX / wRef.current))),
  })).current;
  const lay = (e: LayoutChangeEvent) => { wRef.current = e.nativeEvent.layout.width || 1; setW(wRef.current); };
  return (
    <View style={{ height: 34, justifyContent: 'center' }} onLayout={lay} {...pan.panHandlers}>
      <LinearGradient colors={track as any} start={{ x: 0, y: 0 }} end={{ x: 1, y: 0 }} style={st.track} pointerEvents="none" />
      <View pointerEvents="none" style={[st.thumb, { left: Math.max(0, Math.min(w - 26, value * w - 13)), backgroundColor: thumb || '#fff' }]} />
    </View>
  );
}

export function ColorPicker({ value, onChange, presets }: { value: string; onChange: (hex: string) => void; presets: string[] }) {
  const [hsv, setHsv] = useState<[number, number, number]>(hexToHsv(value));
  const [txt, setTxt] = useState(value);
  const set = (n: [number, number, number]) => { setHsv(n); const hx = hsvToHex(...n); setTxt(hx); onChange(hx); };
  const hue = ['#FF0000', '#FFFF00', '#00FF00', '#00FFFF', '#0000FF', '#FF00FF', '#FF0000'];
  return (
    <View>
      <View style={st.presets}>
        {presets.map((c) => (
          <TouchableOpacity key={c} onPress={() => { setHsv(hexToHsv(c)); setTxt(c); onChange(c); }}
            style={[st.sw, { backgroundColor: c, borderColor: value.toUpperCase() === c.toUpperCase() ? colors.text : 'rgba(255,255,255,0.25)', borderWidth: value.toUpperCase() === c.toUpperCase() ? 3 : 1 }]} />
        ))}
      </View>
      <Text style={st.lbl}>اللون</Text>
      <Slider value={hsv[0] / 360} onChange={(v) => set([v * 360, hsv[1] || 0.6, hsv[2] || 0.8])} track={hue} />
      <Text style={st.lbl}>الدرجة (فاتح ← غامق)</Text>
      <Slider value={hsv[2]} onChange={(v) => set([hsv[0], hsv[1], v])} track={['#000000', hsvToHex(hsv[0], hsv[1] || 1, 1)]} />
      <Text style={st.lbl}>التشبّع</Text>
      <Slider value={hsv[1]} onChange={(v) => set([hsv[0], v, hsv[2]])} track={['#FFFFFF', hsvToHex(hsv[0], 1, hsv[2] || 1)]} />
      <View style={st.hexRow}>
        <TextInput value={txt} onChangeText={(t) => { setTxt(t); if (/^#[0-9a-f]{6}$/i.test(t)) { setHsv(hexToHsv(t)); onChange(t.toUpperCase()); } }}
          autoCapitalize="characters" maxLength={7} style={[st.hex, { color: colors.text, borderColor: colors.glassBorder }]} placeholderTextColor={colors.muted} />
        <View style={[st.sw, { backgroundColor: value, borderColor: colors.glassBorder, borderWidth: 1 }]} />
      </View>
    </View>
  );
}

const st = StyleSheet.create({
  track: { height: 14, borderRadius: 7 },
  thumb: { position: 'absolute', width: 26, height: 26, borderRadius: 13, borderWidth: 3, borderColor: 'rgba(255,255,255,0.9)', top: 4, elevation: 3 },
  presets: { flexDirection: 'row-reverse', flexWrap: 'wrap', gap: 8, marginBottom: 6 },
  sw: { width: 34, height: 34, borderRadius: 17 },
  lbl: { color: '#a9b2d6', fontSize: 12, textAlign: 'right', marginTop: 6 },
  hexRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 10, marginTop: 8 },
  hex: { flex: 1, borderWidth: 1, borderRadius: 14, paddingHorizontal: 14, paddingVertical: 8, fontSize: 16, textAlign: 'center' },
});
