import React from 'react';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Coordinates, CalculationMethod, PrayerTimes } from 'adhan';
import type { WidgetTaskHandlerProps } from 'react-native-android-widget';
import { PrayerWidget, WidgetData } from './PrayerWidget';

const NAMES: Record<string, string> = { fajr: 'الفجر', dhuhr: 'الظهر', asr: 'العصر', maghrib: 'المغرب', isha: 'العشاء' };
const fmt = (d: Date) => d.toLocaleTimeString('ar-EG', { hour: '2-digit', minute: '2-digit' });

async function buildData(): Promise<WidgetData> {
  const saved = await AsyncStorage.getItem('last-coords');
  const c = saved ? JSON.parse(saved) : { latitude: 30.0444, longitude: 31.2357 };
  const coords = new Coordinates(c.latitude, c.longitude);
  const params = CalculationMethod.Egyptian();
  const now = new Date();
  let times = new PrayerTimes(coords, now, params);
  let next = times.nextPrayer();
  let nextDate: Date;
  if (next === 'none' || next === 'sunrise') {
    if (next === 'none') {
      const tomorrow = new Date(now); tomorrow.setDate(now.getDate() + 1);
      times = new PrayerTimes(coords, tomorrow, params);
    }
    next = next === 'sunrise' ? 'dhuhr' : 'fajr';
  }
  nextDate = times.timeForPrayer(next) as Date;
  const mins = Math.max(0, Math.round((nextDate.getTime() - now.getTime()) / 60000));
  const remaining = mins >= 60 ? `بعد ${Math.floor(mins / 60)} س ${mins % 60} د` : `بعد ${mins} د`;
  return {
    nextName: NAMES[next],
    nextTime: fmt(nextDate),
    remaining,
    all: (['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] as const).map((k) => ({ name: NAMES[k], time: fmt(times[k]), active: k === next })),
  };
}

export async function widgetTaskHandler(props: WidgetTaskHandlerProps) {
  switch (props.widgetAction) {
    case 'WIDGET_ADDED':
    case 'WIDGET_UPDATE':
    case 'WIDGET_RESIZED':
      props.renderWidget(<PrayerWidget data={await buildData()} />);
      break;
    default:
      break;
  }
}
