import React from 'react';
import { View } from 'react-native';
import Svg, { Defs, LinearGradient, RadialGradient, Stop, Path, Circle } from 'react-native-svg';

const OUTER = 'M12 2.2c.5 3-1 4.6-2.6 6.4C7.6 10.7 6 12.6 6 15.6 6 19 8.7 21.8 12 21.8s6-2.800 6-6.200c0-2.400-1-4-2.200-5.400-.3 1.200-1 2-1.900 2.400.5-3.200-.3-6.700-1.900-10.400Z';
const INNER = 'M12 11.200c.3 1.600-.9 2.400-1.600 3.500-.5.9-.4 2.600.6 3.600.7.7 1.900.9 2.800.4 1.200-.6 1.600-2 1.200-3.200-.3-1-1-1.600-1.600-2.300-.5-.6-1-1.200-1.400-2Z';

/** Filled gradient flame with a soft glow. `lit` false = grey, no glow. */
export function Flame({ size = 28, lit = true }: { size?: number; lit?: boolean }) {
  return (
    <View style={{ width: size, height: size }}>
      <Svg width={size} height={size} viewBox="0 0 24 24">
        <Defs>
          <LinearGradient id="fo" x1="0" y1="0" x2="0" y2="1">
            <Stop offset="0" stopColor={lit ? '#FFC35A' : '#7C8582'} />
            <Stop offset="0.55" stopColor={lit ? '#FF7A1A' : '#68716E'} />
            <Stop offset="1" stopColor={lit ? '#E5341B' : '#565E5C'} />
          </LinearGradient>
          <LinearGradient id="fi" x1="0" y1="0" x2="0" y2="1">
            <Stop offset="0" stopColor={lit ? '#FFF3B0' : '#9AA3A0'} />
            <Stop offset="1" stopColor={lit ? '#FFB02E' : '#7C8582'} />
          </LinearGradient>
          <RadialGradient id="fg" cx="50%" cy="60%" r="50%">
            <Stop offset="0" stopColor="#FF8A2A" stopOpacity={0.45} />
            <Stop offset="1" stopColor="#FF8A2A" stopOpacity={0} />
          </RadialGradient>
        </Defs>
        {lit && <Circle cx="12" cy="13" r="12" fill="url(#fg)" />}
        <Path d={OUTER} fill="url(#fo)" />
        <Path d={INNER} fill="url(#fi)" />
      </Svg>
    </View>
  );
}
