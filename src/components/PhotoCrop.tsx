import React, { useEffect, useRef, useState } from 'react';
import { View, Image, PanResponder, Text, StyleSheet } from 'react-native';
import { Slider } from './ColorPicker';
import { colors } from '../theme';

type Props = { uri: string; radius: number; zoom: number; cx: number; cy: number; onChange: (z: number, cx: number, cy: number) => void };

/** Frame with the widget's shape: drag to move the photo, slider to zoom. The crop is saved as zoom + centre point. */
export function PhotoCrop({ uri, radius, zoom, cx, cy, onChange }: Props) {
  const [fw, setFw] = useState(0);
  const [nat, setNat] = useState<{ w: number; h: number } | null>(null);
  const fh = fw / 2;
  useEffect(() => {
    let alive = true;
    setNat(null);
    Image.getSize(uri, (w, h) => { if (alive) setNat({ w, h }); }, () => {});
    return () => { alive = false; };
  }, [uri]);

  const st = useRef({ zoom, cx, cy, fw: 0, nat: null as null | { w: number; h: number }, sx: 0, sy: 0 });
  st.current.zoom = zoom; st.current.cx = cx; st.current.cy = cy; st.current.fw = fw; st.current.nat = nat;
  const cb = useRef(onChange); cb.current = onChange;

  const clampC = (z: number, x: number, y: number) => {
    const n = st.current.nat; const f = st.current.fw;
    if (!n || !f) return { x, y };
    const scale = Math.max(f / n.w, (f / 2) / n.h) * z;
    const hx = f / 2 / scale / n.w, hy = f / 4 / scale / n.h;
    return { x: Math.min(1 - hx, Math.max(hx, x)), y: Math.min(1 - hy, Math.max(hy, y)) };
  };

  const pan = useRef(PanResponder.create({
    onStartShouldSetPanResponder: () => true,
    onMoveShouldSetPanResponder: () => true,
    onPanResponderTerminationRequest: () => false,
    onPanResponderGrant: () => { st.current.sx = st.current.cx; st.current.sy = st.current.cy; },
    onPanResponderMove: (_e, g) => {
      const n = st.current.nat; const f = st.current.fw;
      if (!n || !f) return;
      const scale = Math.max(f / n.w, (f / 2) / n.h) * st.current.zoom;
      const c = clampC(st.current.zoom, st.current.sx - g.dx / (n.w * scale), st.current.sy - g.dy / (n.h * scale));
      cb.current(st.current.zoom, c.x, c.y);
    },
  })).current;

  let img: React.ReactNode = null;
  if (nat && fw) {
    const scale = Math.max(fw / nat.w, fh / nat.h) * zoom;
    const c = clampC(zoom, cx, cy);
    img = (
      <Image source={{ uri }} resizeMethod="resize" resizeMode="stretch" fadeDuration={0}
        style={{ position: 'absolute', width: nat.w * scale, height: nat.h * scale, left: fw / 2 - c.x * nat.w * scale, top: fh / 2 - c.y * nat.h * scale }} />
    );
  }
  return (
    <View>
      <View onLayout={(e) => setFw(e.nativeEvent.layout.width)} {...pan.panHandlers}
        style={{ width: '100%', height: fh || 150, borderRadius: radius, overflow: 'hidden', borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass }}>
        {img}
        <View pointerEvents="none" style={[StyleSheet.absoluteFill, { backgroundColor: 'rgba(0,0,0,0.25)' }]} />
        <View pointerEvents="none" style={{ position: 'absolute', bottom: 8, alignSelf: 'center', backgroundColor: 'rgba(0,0,0,0.5)', paddingHorizontal: 10, paddingVertical: 3, borderRadius: 10 }}>
          <Text style={{ color: '#fff', fontSize: 11 }}>اسحب الصورة لتحريكها</Text>
        </View>
      </View>
      <Text style={{ color: colors.muted, fontSize: 13, textAlign: 'right', marginTop: 10, marginBottom: 6 }}>التكبير</Text>
      <Slider value={(zoom - 1) / 3} onChange={(v) => { const z = 1 + v * 3; const c = clampC(z, cx, cy); cb.current(z, c.x, c.y); }} track={['rgba(255,255,255,0.15)', colors.primary]} />
    </View>
  );
}
