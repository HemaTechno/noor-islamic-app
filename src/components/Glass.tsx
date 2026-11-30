import React from 'react';
import { View, StyleSheet, ViewStyle, StyleProp, TouchableOpacity, useWindowDimensions } from 'react-native';
import Svg, { Defs, RadialGradient, Stop, Rect } from 'react-native-svg';
import { LinearGradient } from 'expo-linear-gradient';
import { colors } from '../theme';

/** Full-screen dark background with soft color glows (same look as the ScriptNest site). */
export function Screen({ children }: { children: React.ReactNode }) {
  const { width, height } = useWindowDimensions();
  const glow = (id: string, c: string) => (
    <RadialGradient id={id} cx="50%" cy="50%" r="50%">
      <Stop offset="0" stopColor={c} stopOpacity={colors.light ? 0.35 : 0.55} />
      <Stop offset="1" stopColor={c} stopOpacity={0} />
    </RadialGradient>
  );
  const c1 = colors.primary, c2 = colors.gold, c3 = colors.light ? '#F0CF6B' : '#FF5AAA';
  return (
    <View style={{ flex: 1, backgroundColor: colors.bgTop }}>
      <Svg pointerEvents="none" width={width} height={height} style={StyleSheet.absoluteFill}>
        <Defs>{glow('g1', c1)}{glow('g2', c2)}{glow('g3', c3)}</Defs>
        <Rect x={-width * 0.5} y={-height * 0.2} width={width * 1.6} height={height * 0.7} fill="url(#g1)" />
        <Rect x={width * 0.1} y={height * 0.55} width={width * 1.3} height={height * 0.6} fill="url(#g2)" opacity={0.7} />
        <Rect x={width * 0.2} y={height * 0.15} width={width * 1.1} height={height * 0.4} fill="url(#g3)" opacity={0.35} />
      </Svg>
      {children}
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
    <View style={[s.card, { backgroundColor: strong ? colors.glassStrong : colors.glass, borderColor: colors.glassBorder, }, style]}>
      <View pointerEvents="none" style={[StyleSheet.absoluteFill, { borderRadius: 22, borderTopWidth: 1, borderTopColor: colors.light ? 'rgba(255,255,255,1)' : 'rgba(255,255,255,0.28)' }]} />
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
  orb: { position: 'absolute', width: 260, height: 260, borderRadius: 200, opacity: 0.9 },
  card: {
    backgroundColor: colors.glass,
    borderRadius: 22,
    borderWidth: 1,
    borderColor: colors.glassBorder,
    borderTopColor: 'rgba(255,255,255,0.4)',
    padding: 16,
    overflow: 'hidden',
    shadowColor: '#000',
    shadowOpacity: 0.2,
    shadowRadius: 14,
    shadowOffset: { width: 0, height: 8 },
    elevation: 4,
  },
});
