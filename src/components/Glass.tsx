import React from 'react';
import { View, StyleSheet, ViewStyle, StyleProp, TouchableOpacity } from 'react-native';
import { LinearGradient } from 'expo-linear-gradient';
import { colors } from '../theme';

/** Full-screen gradient background with soft glowing orbs, the base of the liquid glass look. */
export function Screen({ children }: { children: React.ReactNode }) {
  return (
    <LinearGradient colors={[colors.bgTop, colors.bgMid, colors.bgBottom]} style={{ flex: 1 }}>
      <View pointerEvents="none" style={[s.orb, { top: -80, right: -60, backgroundColor: colors.orb1 }]} />
      <View pointerEvents="none" style={[s.orb, { bottom: 120, left: -120, backgroundColor: colors.orb2, width: 320, height: 320 }]} />
      <View pointerEvents="none" style={[s.orb, { top: 320, right: -140, backgroundColor: colors.orb3, width: 300, height: 300 }]} />
      {children}
    </LinearGradient>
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
    <View style={[s.card, { backgroundColor: strong ? colors.glassStrong : colors.glass, borderColor: colors.glassBorder, borderTopColor: colors.glassEdge }, style]}>
      <LinearGradient
        pointerEvents="none"
        colors={colors.light ? ['rgba(255,255,255,0.9)', 'rgba(255,255,255,0.4)', 'rgba(255,255,255,0.6)'] : ['rgba(255,255,255,0.22)', 'rgba(255,255,255,0.02)', 'rgba(255,255,255,0.06)']}
        start={{ x: 0, y: 0 }}
        end={{ x: 1, y: 1 }}
        style={StyleSheet.absoluteFill}
      />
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
    borderRadius: 24,
    borderWidth: 1,
    borderColor: colors.glassBorder,
    borderTopColor: 'rgba(255,255,255,0.4)',
    padding: 16,
    overflow: 'hidden',
    shadowColor: '#000',
    shadowOpacity: 0.3,
    shadowRadius: 16,
    shadowOffset: { width: 0, height: 8 },
    elevation: 4,
  },
});
