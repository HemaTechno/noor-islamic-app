import React from 'react';
import { View, StatusBar, StyleSheet, ViewStyle, StyleProp, TouchableOpacity, useWindowDimensions } from 'react-native';
import Svg, { Defs, RadialGradient, Stop, Rect, LinearGradient as SvgLG } from 'react-native-svg';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { LinearGradient } from 'expo-linear-gradient';
import { colors } from '../theme';

/** Full-screen dark background with soft color glows (same look as the ScriptNest site). */
export function Screen({ children }: { children: React.ReactNode }) {
  const { width, height } = useWindowDimensions();
  const topIns = Math.max(useSafeAreaInsets().top, StatusBar.currentHeight || 0);
  const glow = (id: string, c: string) => (
    <RadialGradient id={id} cx="50%" cy="50%" r="50%">
      <Stop offset="0" stopColor={c} stopOpacity={colors.light ? 0.22 : 0.34} />
      <Stop offset="1" stopColor={c} stopOpacity={0} />
    </RadialGradient>
  );
  const c1 = colors.primary, c2 = colors.gold, c3 = colors.light ? '#F0CF6B' : '#FF5AAA';
  return (
    <View style={{ flex: 1, backgroundColor: colors.bgTop }}>
      <Svg pointerEvents="none" width={width} height={height} style={StyleSheet.absoluteFill}>
        <Defs>{glow('g1', c1)}{glow('g2', c2)}{glow('g3', c3)}</Defs>
        <Rect x={-width * 0.5} y={-height * 0.2} width={width * 1.6} height={height * 0.7} fill="url(#g1)" />
        <Rect x={width * 0.1} y={height * 0.55} width={width * 1.3} height={height * 0.6} fill="url(#g2)" opacity={0.5} />
        <Rect x={width * 0.2} y={height * 0.15} width={width * 1.1} height={height * 0.4} fill="url(#g3)" opacity={0.22} />
      </Svg>
      {children}
      {topIns > 0 && (
        <Svg pointerEvents="none" width={width} height={topIns + 16} style={{ position: 'absolute', top: 0, left: 0, zIndex: 40 }}>
          <Defs>
            <SvgLG id="topfade" x1="0" y1="0" x2="0" y2="1">
              <Stop offset="0" stopColor={colors.bgTop} stopOpacity={1} />
              <Stop offset="0.72" stopColor={colors.bgTop} stopOpacity={0.96} />
              <Stop offset="1" stopColor={colors.bgTop} stopOpacity={0} />
            </SvgLG>
          </Defs>
          <Rect x={0} y={0} width={width} height={topIns + 16} fill="url(#topfade)" />
        </Svg>
      )}
    </View>
  );
}

type Props = {
  children: React.ReactNode;
  style?: StyleProp<ViewStyle>;
  onPress?: () => void;
  strong?: boolean;
  disabled?: boolean;
};

/** Frosted glass card: translucent fill, bright top edge, soft sheen. */
export function Glass({ children, style, onPress, strong, disabled }: Props) {
  const body = (
    <View style={[s.card, { backgroundColor: strong ? colors.glassStrong : colors.card, borderColor: colors.glassBorder }, style]}>
      <LinearGradient pointerEvents="none" colors={colors.light ? ['rgba(255,255,255,0.7)', 'rgba(255,255,255,0)'] : ['rgba(255,255,255,0.10)', 'rgba(255,255,255,0)']} start={{ x: 0.5, y: 0 }} end={{ x: 0.5, y: 1 }} style={s.sheen} />
      {children}
    </View>
  );
  if (!onPress) return body;
  return (
    <TouchableOpacity activeOpacity={0.75} onPress={onPress} disabled={disabled}>
      {body}
    </TouchableOpacity>
  );
}

const s = StyleSheet.create({
  sheen: { position: 'absolute', left: 0, right: 0, top: 0, height: 64 },
  orb: { position: 'absolute', width: 260, height: 260, borderRadius: 200, opacity: 0.9 },
  card: {
    backgroundColor: colors.card,
    borderRadius: 24,
    borderWidth: 1,
    borderColor: colors.glassBorder,
    padding: 16,
    overflow: 'hidden',
  },
});
