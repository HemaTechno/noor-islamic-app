import React from 'react';
import { View, StatusBar, StyleSheet, ViewStyle, StyleProp, TouchableOpacity, useWindowDimensions } from 'react-native';
import Svg, { Defs, RadialGradient, Stop, Rect, LinearGradient as SvgLG } from 'react-native-svg';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { LinearGradient } from 'expo-linear-gradient';
import { colors } from '../theme';

/** The single app-wide background (drawn once, behind the status bar, every screen and both bars). */
export function AppBackground({ children }: { children: React.ReactNode }) {
  const { width, height } = useWindowDimensions();
  const glow = (id: string, c: string) => (
    <RadialGradient id={id} cx="50%" cy="50%" r="50%">
      <Stop offset="0" stopColor={c} stopOpacity={colors.light ? 0.22 : 0.34} />
      <Stop offset="1" stopColor={c} stopOpacity={0} />
    </RadialGradient>
  );
  const c1 = colors.primary, c2 = colors.gold, c3 = colors.primary;
  return (
    <View style={{ flex: 1, backgroundColor: colors.bgTop }}>
      <Svg pointerEvents="none" width={width} height={height + 80} style={StyleSheet.absoluteFill}>
        <Defs>{glow('g1', c1)}{glow('g2', c2)}{glow('g3', c3)}</Defs>
        <Rect x={-width * 0.5} y={-height * 0.3} width={width * 2} height={height * 0.8} fill="url(#g1)" />
        <Rect x={width * 0.1} y={height * 0.55} width={width * 1.3} height={height * 0.6} fill="url(#g2)" opacity={0.5} />
        <Rect x={width * 0.2} y={height * 0.15} width={width * 1.1} height={height * 0.4} fill="url(#g3)" opacity={0.18} />
      </Svg>
      {children}
    </View>
  );
}

/** Screens no longer paint their own background: the app draws one continuous one. */
export function Screen({ children }: { children: React.ReactNode }) {
  return <View style={{ flex: 1 }}>{children}</View>;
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
