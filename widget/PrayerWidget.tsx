import React from 'react';
import { FlexWidget, TextWidget } from 'react-native-android-widget';

export type WidgetData = {
  nextName: string;
  nextTime: string;
  remaining: string;
  all: { name: string; time: string; active: boolean }[];
};

export function PrayerWidget({ data }: { data: WidgetData }) {
  return (
    <FlexWidget
      clickAction="OPEN_APP"
      style={{
        height: 'match_parent',
        width: 'match_parent',
        padding: 14,
        borderRadius: 28,
        flexDirection: 'column',
        justifyContent: 'space-between',
        backgroundGradient: { from: '#0B3B35', to: '#0A1530', orientation: 'TL_BR' },
        borderWidth: 1,
        borderColor: 'rgba(255, 255, 255, 0.25)',
      }}
    >
      <FlexWidget style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center', width: 'match_parent' }}>
        <TextWidget text={data.remaining} style={{ fontSize: 13, color: '#F0CF6B' }} />
        <TextWidget text="بصيرة" style={{ fontSize: 14, color: '#2FBF9B', fontWeight: 'bold' }} />
      </FlexWidget>
      <FlexWidget style={{ flexDirection: 'row', justifyContent: 'center', alignItems: 'center', width: 'match_parent' }}>
        <TextWidget text={data.nextName} style={{ fontSize: 26, color: '#F7F5EC', fontWeight: 'bold' }} />
        <TextWidget text={'   ' + data.nextTime} style={{ fontSize: 26, color: '#F0CF6B' }} />
      </FlexWidget>
      <FlexWidget style={{ flexDirection: 'row', justifyContent: 'space-between', width: 'match_parent' }}>
        {data.all.map((p) => (
          <FlexWidget
            key={p.name}
            style={{
              flexDirection: 'column',
              alignItems: 'center',
              padding: 4,
              borderRadius: 12,
              backgroundColor: p.active ? 'rgba(47, 191, 155, 0.45)' : 'rgba(255, 255, 255, 0.08)',
            }}
          >
            <TextWidget text={p.name} style={{ fontSize: 11, color: '#F7F5EC' }} />
            <TextWidget text={p.time} style={{ fontSize: 11, color: '#F0CF6B' }} />
          </FlexWidget>
        ))}
      </FlexWidget>
    </FlexWidget>
  );
}
