import React, { useEffect, useRef, useState } from 'react';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { View, Text, TouchableOpacity, StyleSheet, Switch, StyleProp, ViewStyle, PanResponder } from 'react-native';
import { colors } from '../theme';
import { Glass } from './Glass';
import { Icon, IconName } from './Icon';

export function Title({ children, icon }: { children: React.ReactNode; icon?: IconName }) {
  return (
    <View style={s.titleRow}>
      <Text style={[s.title, { color: colors.text, marginBottom: 0 }]} numberOfLines={1} maxFontSizeMultiplier={1.15}>{children}</Text>
      {icon && <View style={[s.titleIcon, { backgroundColor: colors.glass, borderColor: colors.glassBorder }]}><Icon name={icon} size={22} color={colors.gold} /></View>}
    </View>
  );
}
export function Section({ children, icon }: { children: React.ReactNode; icon?: IconName }) {
  return (
    <View style={s.secRow}>
      <Text style={[s.section, { color: colors.muted, marginTop: 0, marginBottom: 0 }]}>{children}</Text>
      {icon && <Icon name={icon} size={16} color={colors.gold} />}
    </View>
  );
}

export function Chip({ label, on, onPress, style }: { label: string; on?: boolean; onPress?: () => void; style?: StyleProp<ViewStyle> }) {
  return (
    <TouchableOpacity activeOpacity={0.7} onPress={onPress}
      style={[s.chip, { borderColor: on ? colors.primary : colors.glassBorder, backgroundColor: on ? colors.primary + '40' : colors.glass }, style]}>
      <Text style={{ color: on ? colors.gold : colors.text, fontSize: 14, fontWeight: on ? '600' : '400' }}>{label}</Text>
    </TouchableOpacity>
  );
}

export function Swatch({ color, on, onPress }: { color: string; on?: boolean; onPress: () => void }) {
  return (
    <TouchableOpacity onPress={onPress} style={[s.swatch, { backgroundColor: color, borderColor: on ? colors.text : 'rgba(255,255,255,0.25)', borderWidth: on ? 3 : 1 }]} />
  );
}

export function ToggleRow({ label, sub, value, onChange, icon }: { label: string; sub?: string; value: boolean; onChange: (v: boolean) => void; icon?: IconName }) {
  return (
    <View style={s.row}>
      <Switch value={value} onValueChange={onChange} trackColor={{ true: colors.primary, false: 'rgba(128,128,128,0.3)' }} thumbColor={value ? '#fff' : '#cfd6d3'} />
      {icon && <View style={{ marginLeft: 10 }}><Icon name={icon} size={20} color={colors.gold} /></View>}
      <View style={{ flex: 1, alignItems: 'flex-end', paddingLeft: 12 }}>
        <Text style={[s.label, { color: colors.text }]}>{label}</Text>
        {!!sub && <Text style={[s.sub, { color: colors.muted }]}>{sub}</Text>}
      </View>
    </View>
  );
}

export function Stepper({ label, value, onChange, min, max, step = 1, fmt }: { label: string; value: number; onChange: (v: number) => void; min: number; max: number; step?: number; fmt?: (v: number) => string }) {
  const clamp = (v: number) => Math.min(max, Math.max(min, v));
  return (
    <View style={s.row}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
        <TouchableOpacity onPress={() => onChange(clamp(value - step))} style={[s.stepBtn, { borderColor: colors.glassBorder }]}><Icon name="minus" size={16} color={colors.text} /></TouchableOpacity>
        <Text style={{ color: colors.gold, minWidth: 56, textAlign: 'center', fontSize: 16 }}>{fmt ? fmt(value) : value}</Text>
        <TouchableOpacity onPress={() => onChange(clamp(value + step))} style={[s.stepBtn, { borderColor: colors.glassBorder }]}><Icon name="plus" size={16} color={colors.text} /></TouchableOpacity>
      </View>
      <Text style={[s.label, { color: colors.text, flex: 1, textAlign: 'right', paddingLeft: 10 }]}>{label}</Text>
    </View>
  );
}

export function Card({ children, style }: { children: React.ReactNode; style?: StyleProp<ViewStyle> }) {
  return <Glass style={[{ marginBottom: 12 }, style]}>{children}</Glass>;
}

export function Segmented({ items, value, onChange }: { items: { id: string; label: string; icon?: IconName }[]; value: string; onChange: (id: string) => void }) {
  const compact = items.length > 3;
  return (
    <View style={[s.seg, { backgroundColor: colors.glass, borderColor: colors.glassBorder }]}>
      {items.map((i) => {
        const on = value === i.id;
        return (
          <TouchableOpacity key={i.id} onPress={() => onChange(i.id)} activeOpacity={0.8}
            style={[s.segItem, on && { backgroundColor: colors.primary + '40', borderWidth: 1, borderColor: colors.primary + '88' }]}>
            <View style={s.segInner}>
              {i.icon && !compact && <Icon name={i.icon} size={15} color={on ? colors.text : colors.muted} />}
              <Text numberOfLines={1} allowFontScaling={false}
                style={{ color: on ? colors.gold : colors.muted, fontWeight: on ? '600' : '400', fontSize: compact ? 12.5 : 14.5, flexShrink: 1 }}>
                {i.label}
              </Text>
            </View>
          </TouchableOpacity>
        );
      })}
    </View>
  );
}

/** Per-section side rail (like the collapsible sidebar on the ScriptNest site): icons only, opens to show labels. */
export const RAIL_W = 46;
type RailPref = { side: 'left' | 'right'; hidden: boolean };
let railPref: RailPref = { side: 'right', hidden: false };
const railSubs = new Set<() => void>();
AsyncStorage.getItem('rail-pref').then((v) => { if (v) { try { railPref = { ...railPref, ...JSON.parse(v) }; railSubs.forEach((f) => f()); } catch {} } }).catch(() => {});
const setRail = (p: Partial<RailPref>) => { railPref = { ...railPref, ...p }; AsyncStorage.setItem('rail-pref', JSON.stringify(railPref)).catch(() => {}); railSubs.forEach((f) => f()); };
export function useRail() {
  const [, f] = useState(0);
  useEffect(() => { const fn = () => f((x) => x + 1); railSubs.add(fn); return () => { railSubs.delete(fn); }; }, []);
  const w = railPref.hidden ? 18 : RAIL_W;
  // pad: extra padding only on the rail side; mushaf: same on both sides so margins stay balanced
  const pad = (extra = 0) => (railPref.side === 'right' ? { paddingRight: w + extra } : { paddingLeft: w + extra });
  return { side: railPref.side, hidden: railPref.hidden, w, pad, both: { paddingLeft: w, paddingRight: w } };
}
export function Sidebar({ items, value, onChange, top = 56 }: { items: { id: string; label: string; icon: IconName }[]; value: string; onChange: (id: string) => void; top?: number }) {
  const [open, setOpen] = useState(false);
  const { side, hidden } = useRail();
  const sideRef = useRef(side); sideRef.current = side;
  const pan = useRef(PanResponder.create({
    onMoveShouldSetPanResponder: (_e, g) => Math.abs(g.dx) > 12 && Math.abs(g.dx) > Math.abs(g.dy) * 1.5,
    onPanResponderRelease: (_e, g) => {
      const toCenter = sideRef.current === 'right' ? -g.dx : g.dx;
      if (toCenter > 60) setRail({ side: sideRef.current === 'right' ? 'left' : 'right', hidden: false });
      else if (toCenter < -25) setRail({ hidden: true });
      setOpen(false);
    },
  })).current;
  const pos = side === 'right' ? { right: 3 } : { left: 3 };
  const dir = side === 'right' ? 'row' : 'row-reverse';
  if (hidden) {
    return (
      <View pointerEvents="box-none" style={[{ position: 'absolute', top: top + 40, zIndex: 30 }, side === 'right' ? { right: 0 } : { left: 0 }]} {...pan.panHandlers}>
        <TouchableOpacity activeOpacity={0.7} onPress={() => setRail({ hidden: false })} hitSlop={{ top: 14, bottom: 14, left: 10, right: 10 }}
          style={{ width: 14, height: 54, backgroundColor: colors.light ? 'rgba(255,255,255,0.55)' : 'rgba(255,255,255,0.09)', borderColor: colors.light ? 'rgba(0,0,0,0.10)' : 'rgba(255,255,255,0.18)', borderWidth: 1, borderRadius: 8, alignItems: 'center', justifyContent: 'center' }}>
          <Icon name={side === 'right' ? 'chevL' : 'chevR'} size={12} color={colors.muted} />
        </TouchableOpacity>
      </View>
    );
  }
  return (
    <View pointerEvents="box-none" style={[{ position: 'absolute', top, zIndex: 30 }, pos, { alignItems: side === 'right' ? 'flex-end' : 'flex-start' }]} {...pan.panHandlers}>
      <View style={[s.rail, { backgroundColor: colors.light ? 'rgba(255,255,255,0.55)' : 'rgba(255,255,255,0.07)', borderColor: colors.light ? 'rgba(0,0,0,0.10)' : 'rgba(255,255,255,0.16)', shadowColor: '#000' }]}>
        <TouchableOpacity activeOpacity={0.7} onPress={() => setOpen((o) => !o)} style={[s.railItem, { flexDirection: dir, justifyContent: 'flex-end' }]}>
          {open && <Text style={[s.railTxt, { color: colors.muted }]}>القائمة</Text>}
          <View style={s.railIcon}><Icon name={open ? 'close' : 'menu'} size={17} color={colors.muted} /></View>
        </TouchableOpacity>
        {items.map((i) => {
          const on = value === i.id;
          return (
            <TouchableOpacity key={i.id} activeOpacity={0.75} onPress={() => { onChange(i.id); setOpen(false); }}
              style={[s.railItem, { flexDirection: dir, justifyContent: 'flex-end' }, on && { backgroundColor: colors.primary + '55' }]}>
              {open && <Text numberOfLines={1} style={[s.railTxt, { color: on ? colors.gold : colors.text }]}>{i.label}</Text>}
              <View style={s.railIcon}><Icon name={i.icon} size={19} color={on ? colors.gold : colors.text} /></View>
            </TouchableOpacity>
          );
        })}
        {open && (
          <>
            <TouchableOpacity onPress={() => setRail({ side: side === 'right' ? 'left' : 'right' })} style={[s.railItem, { flexDirection: dir, justifyContent: 'flex-end' }]}>
              <Text style={[s.railTxt, { color: colors.muted }]}>{side === 'right' ? 'انقل لليسار' : 'انقل لليمين'}</Text>
              <View style={s.railIcon}><Icon name={side === 'right' ? 'chevL' : 'chevR'} size={17} color={colors.muted} /></View>
            </TouchableOpacity>
            <TouchableOpacity onPress={() => { setRail({ hidden: true }); setOpen(false); }} style={[s.railItem, { flexDirection: dir, justifyContent: 'flex-end' }]}>
              <Text style={[s.railTxt, { color: colors.muted }]}>إخفاء</Text>
              <View style={s.railIcon}><Icon name={side === 'right' ? 'chevR' : 'chevL'} size={17} color={colors.muted} /></View>
            </TouchableOpacity>
          </>
        )}
      </View>
    </View>
  );
}

export const pad2 = (n: number) => String(n).padStart(2, '0');
export const fmtHM = (h: number, m: number) => {
  const ap = h >= 12 ? 'م' : 'ص';
  const hh = h % 12 === 0 ? 12 : h % 12;
  return `${hh}:${pad2(m)} ${ap}`;
};

const s = StyleSheet.create({
  rail: { borderRadius: 18, borderWidth: 1, padding: 3, gap: 2, elevation: 6, shadowOpacity: 0.28, shadowRadius: 10, shadowOffset: { width: 0, height: 4 } },
  railItem: { alignItems: 'center', borderRadius: 14, minHeight: 36, paddingHorizontal: 2 },
  railIcon: { width: 34, height: 34, alignItems: 'center', justifyContent: 'center' },
  railTxt: { fontSize: 13, marginHorizontal: 4, minWidth: 84, textAlign: 'right' },
  titleRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 12, marginBottom: 14 },
  titleIcon: { width: 42, height: 42, borderRadius: 21, borderWidth: 1, alignItems: 'center', justifyContent: 'center' },
  secRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 8, marginTop: 14, marginBottom: 8, marginRight: 4 },
  title: { fontSize: 30, fontWeight: '700', textAlign: 'right', marginBottom: 14 },
  section: { fontSize: 14, textAlign: 'right', marginTop: 10, marginBottom: 8, marginRight: 4 },
  chip: { paddingHorizontal: 16, paddingVertical: 10, borderRadius: 18, borderWidth: 1, overflow: 'hidden' },
  swatch: { width: 34, height: 34, borderRadius: 17 },
  row: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', paddingVertical: 8 },
  label: { fontSize: 17 },
  sub: { fontSize: 12, marginTop: 2, textAlign: 'right' },
  stepBtn: { width: 34, height: 34, borderRadius: 17, borderWidth: 1, alignItems: 'center', justifyContent: 'center' },
  stepTxt: { fontSize: 20, lineHeight: 22 },
  seg: { flexDirection: 'row-reverse', borderRadius: 20, borderWidth: 1, padding: 4, marginBottom: 14 },
  segItem: { flex: 1, minWidth: 0, alignItems: 'center', justifyContent: 'center', paddingVertical: 9, paddingHorizontal: 4, borderRadius: 16, overflow: 'hidden' },
  segInner: { flexDirection: 'row-reverse', alignItems: 'center', gap: 4, maxWidth: '100%' },
});
