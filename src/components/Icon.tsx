import React from 'react';
import Svg, { Path, Circle, Rect } from 'react-native-svg';
import { colors } from '../theme';

// Stroke icons on a 24px grid (same visual language as the ScriptNest site: thin round strokes).
const P: Record<string, string> = {
  mosque: 'M3 21h18M5 21v-6M19 21v-6M7 15h10M7 15a5 5 0 0 1 10 0M12 10V6.5M12 6.5a1.4 1.4 0 1 0 0-.1M10 21v-3.5a2 2 0 0 1 4 0V21',
  book: 'M2.5 5.5C5 4 8.500 4.200 12 6.500c3.500-2.300 7-2.500 9.500-1V19c-2.500-1.500-6-1.300-9.500 1-3.500-2.300-7-2.500-9.500-1V5.500ZM12 6.500V20',
  heart: 'M12 20s-7.500-4.600-7.500-10.200A4.200 4.200 0 0 1 12 7.600a4.200 4.200 0 0 1 7.500 2.200C19.500 15.400 12 20 12 20Z',
  compass: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18ZM15.500 8.500l-2 5-5 2 2-5 5-2Z',
  bell: 'M6 16V11a6 6 0 0 1 12 0v5l1.500 2h-15L6 16ZM10 21h4',
  bellOff: 'M6 16V11c0-1 .2-2 .7-2.800M9 5.500A6 6 0 0 1 18 11v4M4.500 18H17M10 21h4M3 3l18 18',
  settings: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 5v4M9 15v4',
  sun: 'M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8ZM12 2.500v2M12 19.500v2M2.500 12h2M19.500 12h2M5.300 5.300l1.400 1.400M17.300 17.300l1.400 1.400M5.300 18.700l1.400-1.400M17.300 6.700l1.400-1.400',
  sunrise: 'M12 3v4M5.600 8.600l1.600 1.600M2.500 16h2M19.500 16h2M16.800 10.200l1.600-1.600M7 16a5 5 0 0 1 10 0M3 20h18M9 5.500 12 3l3 2.500',
  sunset: 'M12 7V3M5.600 8.600l1.600 1.600M2.500 16h2M19.500 16h2M16.800 10.200l1.600-1.600M7 16a5 5 0 0 1 10 0M3 20h18M9 4.500 12 7l3-2.500',
  moon: 'M20 14.500A8.500 8.500 0 0 1 9.500 4a8.500 8.500 0 1 0 10.500 10.500Z',
  cloudSun: 'M12 4v1.500M5.500 6.500l1 1M18.500 6.500l-1 1M3 12h1.500M16 12a4 4 0 0 0-7.500-1.500A4 4 0 0 0 9 18h8a3 3 0 0 0-1-6Z',
  check: 'm5 12.500 4.500 4.500L19 7.500',
  checkCircle: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18ZM8 12.500l2.800 2.800L16 9.500',
  flame: 'M12 21c3.500 0 6-2.500 6-6 0-3-2-4.500-3-7-1.500 1-2.500 2.500-2.500 4C11 10 10 9 10.500 5.500 7.500 8 6 11 6 15c0 3.500 2.500 6 6 6Z',
  cube: 'M12 3 4 7.500v9L12 21l8-4.500v-9L12 3ZM4 7.500l8 4.500 8-4.500M12 12v9',
  bookmark: 'M7 4h10a1 1 0 0 1 1 1v15l-6-4-6 4V5a1 1 0 0 1 1-1Z',
  download: 'M12 4v11M7.500 11 12 15.500 16.500 11M5 20h14',
  menu: 'M4 7h16M4 12h16M4 17h16',
  chevL: 'm14.500 6-6 6 6 6',
  chevR: 'm9.500 6 6 6-6 6',
  plus: 'M12 5v14M5 12h14',
  minus: 'M5 12h14',
  star: 'm12 3.500 2.600 5.400 5.900.8-4.300 4.100 1 5.800L12 16.800l-5.200 2.800 1-5.800L3.500 9.700l5.900-.8L12 3.500Z',
  leaf: 'M5 19c0-8 5-14 15-14 0 10-5 15-13 15M5 19c3-5 6-8 10-10',
  utensils: 'M7 3v8a2 2 0 0 0 2 2v8M7 3v6M11 3v6M9 3v6M17 3c-2 2-3 5-3 8h3v10',
  clock: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18ZM12 7.500V12l3 2',
  sparkles: 'M12 3l1.800 5.200L19 10l-5.200 1.800L12 17l-1.800-5.200L5 10l5.200-1.800L12 3ZM19 16l.8 2.200L22 19l-2.200.8L19 22l-.8-2.200L16 19l2.200-.8L19 16Z',
  hand: 'M8 13V6a1.500 1.500 0 0 1 3 0v5M11 11V4.500a1.500 1.500 0 0 1 3 0V11M14 11V6a1.500 1.500 0 0 1 3 0v7a7 7 0 0 1-7 7h-1a5 5 0 0 1-4-2L3.500 14a1.500 1.500 0 0 1 2.400-1.800L8 14.500',
  tasbih: 'M12 4a2 2 0 1 0 0 .1M18 8a2 2 0 1 0 0 .1M18 16a2 2 0 1 0 0 .1M12 20a2 2 0 1 0 0 .1M6 16a2 2 0 1 0 0 .1M6 8a2 2 0 1 0 0 .1M12 22v2',
  palette: 'M12 3a9 9 0 1 0 0 18c1.500 0 2-1 1.600-2.200-.4-1.200.3-2.300 1.600-2.300H17a4 4 0 0 0 4-4C21 6.500 17 3 12 3ZM7.500 11.500h.01M10 7.500h.01M15 7.500h.01',
  location: 'M12 21s-6.500-5.500-6.500-11a6.500 6.500 0 0 1 13 0c0 5.500-6.500 11-6.500 11ZM12 7.500a2.500 2.500 0 1 0 0 5 2.500 2.500 0 0 0 0-5Z',
  calendar: 'M4 6.500h16V20H4V6.500ZM4 11h16M8 4v4M16 4v4',
  close: 'M6 6l12 12M18 6 6 18',
  arrowUpRight: 'M7 17 17 7M9 7h8v8',
  info: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18ZM12 11v5M12 8h.01',
  volume: 'M4 9.500v5h3.500L12 18.500v-13L7.500 9.500H4ZM15.500 9a4 4 0 0 1 0 6M18 6.500a8 8 0 0 1 0 11',
  repeat: 'M17 3l3 3-3 3M4 11V9a3 3 0 0 1 3-3h13M7 21l-3-3 3-3M20 13v2a3 3 0 0 1-3 3H4',
  reset: 'M4 4v5h5M5 9a8 8 0 1 1-1 5',
};

export type IconName = keyof typeof P;
export const hasIcon = (n?: string): n is IconName => !!n && n in P;

export function Icon({ name, size = 22, color, stroke = 1.7 }: { name: IconName; size?: number; color?: string; stroke?: number }) {
  const d = P[name] || P.star;
  return (
    <Svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke={color || colors.text} strokeWidth={stroke} strokeLinecap="round" strokeLinejoin="round">
      <Path d={d} />
    </Svg>
  );
}
