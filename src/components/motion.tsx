import React, { useEffect, useRef, useState } from 'react';
import { Animated, Easing, StyleProp, StyleSheet, TextStyle, View, ViewStyle } from 'react-native';
import Svg, { Path } from 'react-native-svg';
import { LinearGradient } from 'expo-linear-gradient';
import { colors } from '../theme';

const APath = Animated.createAnimatedComponent(Path);

/**
 * Motion set for بصيرة.
 * The feel and timing are taken from the ui-moments gallery (MIT), rewritten for React Native:
 * nothing here loads a native module, so the app start path stays untouched.
 */

/** Odometer: the number rolls in the direction of the change (in on a count up, out on a count down). */
export function RollingNumber({ value, style, duration = 230 }: { value: number; style?: StyleProp<TextStyle>; duration?: number }) {
  const flat = (StyleSheet.flatten(style) || {}) as TextStyle;
  const fs = typeof flat.fontSize === 'number' ? flat.fontSize : 16;
  const lh = typeof flat.lineHeight === 'number' ? flat.lineHeight : Math.round(fs * 1.16);
  const [pair, setPair] = useState({ prev: value, cur: value, up: true });
  const t = useRef(new Animated.Value(1)).current;
  const last = useRef(value);

  useEffect(() => {
    if (value === last.current) return;
    const up = value > last.current;
    setPair({ prev: last.current, cur: value, up });
    last.current = value;
    t.setValue(0);
    Animated.timing(t, { toValue: 1, duration, easing: Easing.out(Easing.cubic), useNativeDriver: true }).start();
  }, [value, duration, t]);

  const outStyle = {
    opacity: t.interpolate({ inputRange: [0, 0.6, 1], outputRange: [1, 0, 0] }),
    transform: [{ translateY: t.interpolate({ inputRange: [0, 1], outputRange: [0, pair.up ? -lh : lh] }) }],
  };
  const inStyle = {
    opacity: t.interpolate({ inputRange: [0, 0.4, 1], outputRange: [0, 0, 1] }),
    transform: [{ translateY: t.interpolate({ inputRange: [0, 1], outputRange: [pair.up ? lh : -lh, 0] }) }],
  };
  const base = [style, { position: 'absolute' as const, left: 0, right: 0, textAlign: 'center' as const, lineHeight: lh }];
  return (
    <View style={{ height: lh, justifyContent: 'center', overflow: 'hidden' }}>
      <Animated.Text numberOfLines={1} allowFontScaling={false} style={[base, outStyle]}>{pair.prev}</Animated.Text>
      <Animated.Text numberOfLines={1} allowFontScaling={false} style={[base, inStyle]}>{pair.cur}</Animated.Text>
    </View>
  );
}

/** Stroke check: the tick draws itself, the way a pen would. */
export function StrokeCheck({ size = 15, color = colors.primary, strokeWidth = 2.6, duration = 420 }: { size?: number; color?: string; strokeWidth?: number; duration?: number }) {
  const a = useRef(new Animated.Value(0)).current;
  useEffect(() => {
    a.setValue(0);
    Animated.timing(a, { toValue: 1, duration, easing: Easing.out(Easing.cubic), useNativeDriver: false }).start();
  }, [size, color, duration, a]);
  const L = size * 1.4;
  const d = `M${size * 0.16} ${size * 0.55} L${size * 0.42} ${size * 0.79} L${size * 0.86} ${size * 0.2}`;
  return (
    <Svg width={size} height={size}>
      <APath
        d={d}
        stroke={color}
        strokeWidth={strokeWidth}
        fill="none"
        strokeLinecap="round"
        strokeLinejoin="round"
        strokeDasharray={`${L}`}
        strokeDashoffset={a.interpolate({ inputRange: [0, 1], outputRange: [L, 0] }) as unknown as number}
      />
    </Svg>
  );
}

/** Ink switch: the thumb glides, the track fills, and a drop of ink spreads out of the thumb when it turns on. */
export function InkSwitch({ value, onChange, disabled, width = 52, height = 32, color }: { value: boolean; onChange: (v: boolean) => void; disabled?: boolean; width?: number; height?: number; color?: string }) {
  const on = useRef(new Animated.Value(value ? 1 : 0)).current;
  const spill = useRef(new Animated.Value(1)).current;
  const press = useRef(new Animated.Value(0)).current;
  const first = useRef(true);
  const tint = color || colors.primary;

  useEffect(() => {
    if (first.current) { first.current = false; on.setValue(value ? 1 : 0); return; }
    Animated.spring(on, { toValue: value ? 1 : 0, friction: 9, tension: 90, useNativeDriver: false }).start();
    if (value) {
      spill.setValue(0);
      Animated.timing(spill, { toValue: 1, duration: 460, easing: Easing.out(Easing.quad), useNativeDriver: true }).start();
    }
  }, [value, on, spill]);

  const pad = 3;
  const T = height - pad * 2;
  const travel = width - pad * 2 - T;
  const trackBg = on.interpolate({ inputRange: [0, 1], outputRange: ['rgba(128,128,128,0.32)', tint] });
  const tx = on.interpolate({ inputRange: [0, 1], outputRange: [0, -travel] }); // RTL: on sits to the left
  const scale = press.interpolate({ inputRange: [0, 1], outputRange: [1, 0.94] });

  return (
    <Animated.View style={{ transform: [{ scale }] }}>
      <View
        onStartShouldSetResponder={() => !disabled}
        onResponderGrant={() => { Animated.timing(press, { toValue: 1, duration: 90, useNativeDriver: true }).start(); }}
        onResponderRelease={() => {
          Animated.spring(press, { toValue: 0, friction: 6, tension: 140, useNativeDriver: true }).start();
          if (!disabled) onChange(!value);
        }}
        onResponderTerminate={() => { Animated.spring(press, { toValue: 0, friction: 6, tension: 140, useNativeDriver: true }).start(); }}
        style={{ width, height, opacity: disabled ? 0.45 : 1 }}
      >
        <Animated.View style={{ width, height, borderRadius: height / 2, backgroundColor: trackBg, borderWidth: 1, borderColor: colors.glassBorder, overflow: 'hidden' }}>
          <Animated.View
            pointerEvents="none"
            style={{
              position: 'absolute',
              left: pad + T / 2 - T,
              top: pad + T / 2 - T,
              width: T * 2,
              height: T * 2,
              borderRadius: T,
              backgroundColor: '#FFFFFF',
              opacity: spill.interpolate({ inputRange: [0, 1], outputRange: [0.34, 0] }),
              transform: [{ scale: spill.interpolate({ inputRange: [0, 1], outputRange: [0.3, 1.7] }) }],
            }}
          />
          <Animated.View style={{ position: 'absolute', left: pad + travel, top: pad, width: T, height: T, borderRadius: T / 2, backgroundColor: '#FFFFFF', transform: [{ translateX: tx }] }} />
        </Animated.View>
      </View>
    </Animated.View>
  );
}

/** Tide progress: the water level springs toward its new height instead of jumping. */
export function TideBar({ progress, height = 6, color, trackColor, style }: { progress: number; height?: number; color?: string; trackColor?: string; style?: StyleProp<ViewStyle> }) {
  const a = useRef(new Animated.Value(Math.max(0, Math.min(1, progress || 0)))).current;
  useEffect(() => {
    Animated.spring(a, { toValue: Math.max(0, Math.min(1, progress || 0)), friction: 8, tension: 60, useNativeDriver: false }).start();
  }, [progress, a]);
  const w = a.interpolate({ inputRange: [0, 1], outputRange: ['0%', '100%'] });
  const r = height / 2;
  return (
    <View style={[{ height, borderRadius: r, backgroundColor: trackColor ?? colors.glassBorder, overflow: 'hidden' }, style]}>
      <Animated.View style={{ height, width: w, borderRadius: r, backgroundColor: color ?? colors.gold }}>
        <LinearGradient pointerEvents="none" colors={['rgba(255,255,255,0.45)', 'rgba(255,255,255,0)']} start={{ x: 0, y: 0 }} end={{ x: 0, y: 1 }} style={StyleSheet.absoluteFill} />
      </Animated.View>
    </View>
  );
}
