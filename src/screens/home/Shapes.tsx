import React, { useEffect, useState } from 'react';
import { View, Text, StyleSheet, TouchableOpacity } from 'react-native';
import Svg, { Circle } from 'react-native-svg';
import { colors, lazyStyles } from '../../theme';
import { Icon, IconName } from '../../components/Icon';
import { fmtTime, PRAYER_NAMES } from '../../prayer';
import type { Day } from '../../prayer';
import type { PrayerKey } from '../../settings';

/**
 * The home screen, in five shapes.
 *
 * Every shape draws the same data and the same two actions (confirm a prayer, mute its alert), so a
 * shape is a layout choice only: the colour palette comes from the theme, and switching either one
 * never changes what the screen can do. `PrayerScreen` picks one from settings.homeShape.
 */

export type HomeShapeProps = {
  now: Date;
  today: Day;
  next: PrayerKey;
  nextTime: Date;
  prevTime: Date;
  /** 0..1 through the stretch between the previous prayer and the next one. */
  progress: number;
  isDone: (k: PrayerKey) => boolean;
  alertOn: (k: PrayerKey) => boolean;
  onToggleAlert: (k: PrayerKey) => void;
  onToggleDone: (k: PrayerKey) => void;
  onInbox: () => void;
  unseen: number;
  hijri: string;
  greg: string;
  sourceNote: string;
};

const FIVE: PrayerKey[] = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
const ICONS: Record<PrayerKey, IconName> = { fajr: 'sunrise', sunrise: 'sun', dhuhr: 'sun', asr: 'cloudSun', maghrib: 'sunset', isha: 'moon' };

const pad = (n: number) => String(n).padStart(2, '0');

/** Ticks once a second on its own, so the rest of the screen is not re-rendered every second. */
function useCountdown(target: Date) {
  const [left, setLeft] = useState(() => Math.max(0, target.getTime() - Date.now()));
  useEffect(() => {
    setLeft(Math.max(0, target.getTime() - Date.now()));
    const t = setInterval(() => setLeft(Math.max(0, target.getTime() - Date.now())), 1000);
    return () => clearInterval(t);
  }, [target]);
  return {
    h: Math.floor(left / 3600000),
    m: Math.floor((left % 3600000) / 60000),
    s: Math.floor((left % 60000) / 1000),
    clock: `${pad(Math.floor(left / 3600000))}:${pad(Math.floor((left % 3600000) / 60000))}:${pad(Math.floor((left % 60000) / 1000))}`,
    short: `${pad(Math.floor(left / 3600000))}:${pad(Math.floor((left % 3600000) / 60000))}`,
  };
}

/** "باقي ساعتين و12 دقيقة" — plain words, not a second copy of the clock. */
function leftWords(h: number, m: number) {
  const hour = (n: number) => (n === 1 ? 'ساعة' : n === 2 ? 'ساعتين' : `${n} ساعات`);
  const min = (n: number) => (n === 1 ? 'دقيقة' : n === 2 ? 'دقيقتين' : `${n} دقايق`);
  if (h === 0 && m === 0) return 'باقي ثواني';
  if (h === 0) return `باقي ${min(m)}`;
  if (m === 0) return `باقي ${hour(h)}`;
  return `باقي ${hour(h)} و${min(m)}`;
}

function Header({ hijri, greg, unseen, onInbox }: { hijri: string; greg: string; unseen: number; onInbox: () => void }) {
  return (
    <View style={s.headRow}>
      <View style={{ flex: 1, alignItems: 'flex-end' }}>
        <Text style={s.headLbl}>بصيرة</Text>
        <Text style={s.headDate} maxFontSizeMultiplier={1.15}>{greg}</Text>
        <Text style={s.headHijri} maxFontSizeMultiplier={1.15}>{hijri}</Text>
      </View>
      <TouchableOpacity onPress={onInbox} hitSlop={10} style={s.bellBtn}>
        <Icon name="bell" size={22} />
        {unseen > 0 && <View style={s.dot}><Text style={{ color: '#fff', fontSize: 10 }}>{unseen}</Text></View>}
      </TouchableOpacity>
    </View>
  );
}

function Check({ on, locked, onPress }: { on: boolean; locked: boolean; onPress: () => void }) {
  return (
    <TouchableOpacity onPress={onPress} hitSlop={10}
      style={[s.check, on && { backgroundColor: colors.primary, borderColor: colors.primary }, locked && { borderColor: 'rgba(128,128,128,0.28)', opacity: 0.7 }]}>
      {on ? <Icon name="check" size={15} color="#fff" stroke={2.4} /> : (locked ? <Icon name="lock" size={12} color={colors.muted} /> : null)}
    </TouchableOpacity>
  );
}

function Bell({ on, onPress }: { on: boolean; onPress: () => void }) {
  return (
    <TouchableOpacity onPress={onPress} hitSlop={10} style={s.bell}>
      <Icon name={on ? 'bell' : 'bellOff'} size={19} color={on ? colors.text : colors.muted} />
    </TouchableOpacity>
  );
}

function SourceNote({ text }: { text: string }) {
  if (!text) return null;
  return <Text style={s.sourceNote}>{text}</Text>;
}

/** A prayer row: bell, time, check, name, icon. `rail` adds the timeline node and the connector. */
function PrayerRow(p: HomeShapeProps & { k: PrayerKey; rail?: boolean; first?: boolean; last?: boolean; small?: boolean }) {
  const { k, today, next, now, isDone, alertOn, onToggleAlert, onToggleDone, rail, first, last, small } = p;
  const isNext = next === k;
  const done = isDone(k);
  const locked = !done && now.getTime() < today[k].getTime();
  const name = PRAYER_NAMES[k];
  return (
    <View style={[s.row, isNext && !rail && { backgroundColor: colors.primary + '26', borderRadius: 16 }]}>
      {rail ? (
        <View style={s.railCol}>
          <View style={[s.railDot, isNext && { backgroundColor: colors.primary, borderColor: colors.primary }, done && { backgroundColor: colors.muted, borderColor: colors.muted }]} />
          {!first && <View style={[s.railLine, s.railUp]} />}
          {!last && <View style={[s.railLine, s.railDown]} />}
        </View>
      ) : null}
      <Text style={[s.rowName, small && { fontSize: 13 }, isNext && { color: colors.primary, fontWeight: '700' }, locked && !isNext && { color: colors.muted }]} maxFontSizeMultiplier={1.15}>{name}</Text>
      {k !== 'sunrise' && <Check on={done} locked={locked} onPress={() => onToggleDone(k)} />}
      {!rail ? <View style={{ marginRight: 8 }}><Icon name={ICONS[k]} size={20} color={isNext ? colors.primary : colors.muted} /></View> : null}
      <View style={{ flex: 1 }} />
      <Text style={[s.rowTime, small && { fontSize: 13 }]} maxFontSizeMultiplier={1.15}>{fmtTime(today[k])}</Text>
      <Bell on={alertOn(k)} onPress={() => onToggleAlert(k)} />
    </View>
  );
}

// ------------------------------------------------------------------ ring (default)
export function HomeRing(p: HomeShapeProps) {
  const c = useCountdown(p.nextTime);
  const R = 96;
  const C = 2 * Math.PI * R;
  return (
    <View>
      <Header hijri={p.hijri} greg={p.greg} unseen={p.unseen} onInbox={p.onInbox} />
      <View style={s.ringWrap}>
        <Svg width={R * 2 + 12} height={R * 2 + 12}>
          <Circle cx={R + 6} cy={R + 6} r={R} stroke={colors.glassBorder} strokeWidth={5} fill="none" />
          <Circle cx={R + 6} cy={R + 6} r={R} stroke={colors.primary} strokeWidth={5} fill="none"
            strokeDasharray={`${C} ${C}`} strokeDashoffset={C * (1 - Math.min(1, Math.max(0, p.progress)))}
            strokeLinecap="round" transform={`rotate(-90 ${R + 6} ${R + 6})`} />
        </Svg>
        <View style={s.ringInner} pointerEvents="none">
          <Text style={s.ringLbl}>الصلاة القادمة</Text>
          <Text style={s.ringName} maxFontSizeMultiplier={1.1}>{PRAYER_NAMES[p.next]}</Text>
          <Text style={s.ringClock} maxFontSizeMultiplier={1.1}>{c.short}</Text>
        </View>
      </View>
      <Text style={s.ringAt}>الأذان {fmtTime(p.nextTime)}</Text>
      <Text style={s.ringLeft}>{leftWords(c.h, c.m)}</Text>
      <View style={s.sep} />
      <Text style={s.secLbl}>مواقيت اليوم</Text>
      <View style={s.table}>
        {FIVE.map((k, i) => (
          <View key={k}>
            {i > 0 && <View style={s.hair} />}
            <PrayerRow {...p} k={k} />
          </View>
        ))}
        <View style={s.hair} />
        <PrayerRow {...p} k="sunrise" small />
      </View>
      <SourceNote text={p.sourceNote} />
    </View>
  );
}

// ------------------------------------------------------------------ list (asymmetric)
export function HomeList(p: HomeShapeProps) {
  const c = useCountdown(p.nextTime);
  return (
    <View>
      <Header hijri={p.hijri} greg={p.greg} unseen={p.unseen} onInbox={p.onInbox} />
      <View style={s.heroRow}>
        <View style={{ flex: 1, alignItems: 'flex-end' }}>
          <Text style={s.secLbl}>الصلاة القادمة</Text>
          <Text style={s.heroName} maxFontSizeMultiplier={1.1}>{PRAYER_NAMES[p.next]}</Text>
          <Text style={s.heroAt}>{fmtTime(p.nextTime)}</Text>
        </View>
        <View style={{ alignItems: 'flex-start' }}>
          <Text style={s.heroLbl}>باقي على الأذان</Text>
          <Text style={s.heroClock} maxFontSizeMultiplier={1.1}>{c.clock}</Text>
        </View>
      </View>
      <View style={s.sep} />
      <Text style={s.secLbl}>مواقيت اليوم</Text>
      <View style={s.table}>
        {FIVE.map((k, i) => (
          <View key={k}>
            {i > 0 && <View style={s.hair} />}
            <PrayerRow {...p} k={k} />
          </View>
        ))}
        <View style={s.hair} />
        <PrayerRow {...p} k="sunrise" small />
      </View>
      <SourceNote text={p.sourceNote} />
    </View>
  );
}

// ------------------------------------------------------------------ rail (timeline)
export function HomeRail(p: HomeShapeProps) {
  const c = useCountdown(p.nextTime);
  return (
    <View>
      <Header hijri={p.hijri} greg={p.greg} unseen={p.unseen} onInbox={p.onInbox} />
      <View style={s.heroRow}>
        <View style={{ flex: 1, alignItems: 'flex-end' }}>
          <Text style={s.secLbl}>الصلاة القادمة</Text>
          <Text style={[s.heroName, { fontSize: 40 }]} maxFontSizeMultiplier={1.1}>{PRAYER_NAMES[p.next]}</Text>
          <Text style={s.heroAt}>{fmtTime(p.nextTime)}</Text>
        </View>
        <View style={{ alignItems: 'flex-start' }}>
          <Text style={s.heroLbl}>باقي على الأذان</Text>
          <Text style={[s.heroClock, { fontSize: 30 }]} maxFontSizeMultiplier={1.1}>{c.clock}</Text>
        </View>
      </View>
      <View style={s.sep} />
      <View style={{ paddingRight: 26 }}>
        {FIVE.map((k, i) => (
          <View key={k}>
            <PrayerRow {...p} k={k} rail first={i === 0} last={i === FIVE.length - 1} />
          </View>
        ))}
      </View>
      <View style={{ paddingRight: 26, marginTop: 6 }}>
        <PrayerRow {...p} k="sunrise" small rail />
      </View>
      <SourceNote text={p.sourceNote} />
    </View>
  );
}

// ------------------------------------------------------------------ board (timetable strip)
export function HomeBoard(p: HomeShapeProps) {
  const c = useCountdown(p.nextTime);
  return (
    <View>
      <Header hijri={p.hijri} greg={p.greg} unseen={p.unseen} onInbox={p.onInbox} />
      <View style={s.band}>
        <Text style={s.bandLbl}>الصلاة القادمة</Text>
        <Text style={s.bandClock} maxFontSizeMultiplier={1.1}>{c.clock}</Text>
        <Text style={s.bandAt}>الأذان {fmtTime(p.nextTime)}</Text>
      </View>
      <Text style={[s.secLbl, { marginTop: 14 }]}>مواقيت اليوم</Text>
      <View style={s.strip}>
        {FIVE.map((k, i) => {
          const isNext = p.next === k;
          const done = p.isDone(k);
          return (
            <TouchableOpacity key={k} activeOpacity={0.8} onPress={() => p.onToggleDone(k)}
              onLongPress={() => p.onToggleAlert(k)}
              style={[s.cell, isNext && { backgroundColor: colors.primary + '22', borderRadius: 12 }, i > 0 && !isNext && { borderRightWidth: 1, borderRightColor: colors.glassBorder }]}>
              <Text style={[s.cellName, isNext && { color: colors.primary, fontWeight: '700' }]} maxFontSizeMultiplier={1.1}>{PRAYER_NAMES[k]}</Text>
              <Text style={[s.cellTime, isNext && { color: colors.primary }]} maxFontSizeMultiplier={1.1}>{fmtTime(p.today[k])}</Text>
              <View style={[s.cellMark, done && { backgroundColor: colors.primary, borderColor: colors.primary }]}>
                {done ? <Icon name="check" size={9} color="#fff" stroke={3} /> : null}
              </View>
            </TouchableOpacity>
          );
        })}
      </View>
      <View style={[s.row, { marginTop: 6 }]}>
        <Text style={[s.rowName, { color: colors.muted }]}>الشروق</Text>
        <View style={{ marginRight: 8 }}><Icon name="sun" size={18} color={colors.muted} /></View>
        <View style={{ flex: 1 }} />
        <Text style={s.rowTime} maxFontSizeMultiplier={1.15}>{fmtTime(p.today.sunrise)}</Text>
        <Bell on={p.alertOn('sunrise')} onPress={() => p.onToggleAlert('sunrise')} />
      </View>
      <SourceNote text={p.sourceNote} />
    </View>
  );
}

// ------------------------------------------------------------------ split (two-tone)
export function HomeSplit(p: HomeShapeProps) {
  const c = useCountdown(p.nextTime);
  return (
    <View>
      <View style={s.splitTop}>
        <View style={s.splitHead}>
          <Text style={s.splitLogo}>بصيرة</Text>
          <Text style={s.splitDate} maxFontSizeMultiplier={1.15}>{p.greg}</Text>
          <Text style={s.splitHijri} maxFontSizeMultiplier={1.15}>{p.hijri}</Text>
        </View>
        <Text style={s.splitLbl}>الصلاة القادمة</Text>
        <Text style={s.splitName} maxFontSizeMultiplier={1.1}>{PRAYER_NAMES[p.next]}</Text>
        <Text style={s.splitClock} maxFontSizeMultiplier={1.1}>{c.clock}</Text>
        <Text style={s.splitAt}>الأذان {fmtTime(p.nextTime)}</Text>
        <Text style={s.splitLeft}>{leftWords(c.h, c.m)}</Text>
        <View style={s.splitTick} />
        <TouchableOpacity onPress={p.onInbox} hitSlop={10} style={s.splitBell}>
          <Icon name="bell" size={20} color={colors.muted} />
          {p.unseen > 0 && <View style={s.dot}><Text style={{ color: '#fff', fontSize: 10 }}>{p.unseen}</Text></View>}
        </TouchableOpacity>
      </View>
      <View style={s.splitStrip}>
        {FIVE.map((k, i) => {
          const isNext = p.next === k;
          const done = p.isDone(k);
          return (
            <TouchableOpacity key={k} activeOpacity={0.8} onPress={() => p.onToggleDone(k)}
              onLongPress={() => p.onToggleAlert(k)}
              style={[s.splitCell, i > 0 && { borderRightWidth: 1, borderRightColor: colors.glassBorder }]}>
              <Text style={[s.splitCellName, isNext && { color: colors.primary, fontWeight: '700' }]} maxFontSizeMultiplier={1.1}>{PRAYER_NAMES[k]}</Text>
              <Text style={[s.splitCellTime, isNext && { fontWeight: '700' }]} maxFontSizeMultiplier={1.1}>{fmtTime(p.today[k])}</Text>
              {done && <View style={s.splitDone} />}
            </TouchableOpacity>
          );
        })}
      </View>
      <View style={[s.row, { paddingHorizontal: 4, marginTop: 4 }]}>
        <Text style={[s.rowName, { color: colors.muted }]}>الشروق</Text>
        <View style={{ marginRight: 8 }}><Icon name="sun" size={18} color={colors.muted} /></View>
        <View style={{ flex: 1 }} />
        <Text style={s.rowTime} maxFontSizeMultiplier={1.15}>{fmtTime(p.today.sunrise)}</Text>
        <Bell on={p.alertOn('sunrise')} onPress={() => p.onToggleAlert('sunrise')} />
      </View>
      <SourceNote text={p.sourceNote} />
    </View>
  );
}

export const HOME_SHAPES: { id: 'ring' | 'list' | 'rail' | 'board' | 'split'; name: string; sub: string; Comp: (p: HomeShapeProps) => React.ReactElement }[] = [
  { id: 'ring', name: 'حلقة', sub: 'حلقة تقدّم حوالين العدّاد، والمواقيت جدول', Comp: HomeRing },
  { id: 'list', name: 'ليلي', sub: 'اسم الصلاة كبير والعدّاد جنبه، والمواقيت قايمة', Comp: HomeList },
  { id: 'rail', name: 'عمود', sub: 'المواقيت على خط زمني رأسي بالنقط', Comp: HomeRail },
  { id: 'board', name: 'لوحة', sub: 'الخمسة في صف واحد زي جدول، كله في شاشة', Comp: HomeBoard },
  { id: 'split', name: 'نصّين', sub: 'فوق غامق فيه العدّاد، وتحت المواقيت على سطر', Comp: HomeSplit },
];

const s = lazyStyles(() => StyleSheet.create({
  headRow: { flexDirection: 'row-reverse', alignItems: 'flex-start', marginBottom: 10 },
  headLbl: { color: colors.gold, fontSize: 13, fontWeight: '700', letterSpacing: 0.3 },
  headDate: { color: colors.muted, fontSize: 12.5, marginTop: 2 },
  headHijri: { color: colors.muted, fontSize: 11, marginTop: 1, opacity: 0.8 },
  bellBtn: { padding: 6, marginTop: 2 },
  dot: { position: 'absolute', top: 0, left: 0, minWidth: 15, height: 15, borderRadius: 8, backgroundColor: '#E0483E', alignItems: 'center', justifyContent: 'center', paddingHorizontal: 3 },

  ringWrap: { alignSelf: 'center', alignItems: 'center', justifyContent: 'center', marginTop: 4 },
  ringInner: { position: 'absolute', alignItems: 'center', justifyContent: 'center' },
  ringLbl: { color: colors.muted, fontSize: 11.5 },
  ringName: { color: colors.text, fontFamily: 'Amiri', fontSize: 40, marginTop: 2 },
  ringClock: { color: colors.primary, fontSize: 26, fontVariant: ['tabular-nums'], marginTop: 2, fontWeight: '600' },
  ringAt: { color: colors.text, fontSize: 14, textAlign: 'center', marginTop: 10, fontWeight: '600' },
  ringLeft: { color: colors.muted, fontSize: 12, textAlign: 'center', marginTop: 3 },

  sep: { height: 1, backgroundColor: colors.glassBorder, marginVertical: 14 },
  secLbl: { color: colors.muted, fontSize: 12, textAlign: 'right', marginBottom: 6 },
  table: { borderRadius: 16 },
  hair: { height: 1, backgroundColor: colors.glassBorder, opacity: 0.7 },

  row: { flexDirection: 'row-reverse', alignItems: 'center', paddingVertical: 9, paddingHorizontal: 8 },
  rowName: { color: colors.text, fontSize: 15, fontWeight: '600' },
  rowTime: { color: colors.text, fontSize: 15, fontVariant: ['tabular-nums'], marginHorizontal: 6, minWidth: 54, textAlign: 'left' },
  bell: { padding: 4 },
  check: { width: 22, height: 22, borderRadius: 11, borderWidth: 1.4, borderColor: colors.glassBorder, alignItems: 'center', justifyContent: 'center', marginRight: 6 },
  sourceNote: { color: colors.muted, fontSize: 10.5, textAlign: 'center', marginTop: 8, opacity: 0.85 },

  railCol: { width: 16, alignItems: 'center', alignSelf: 'stretch', justifyContent: 'center' },
  railDot: { width: 9, height: 9, borderRadius: 5, borderWidth: 1.4, borderColor: colors.glassBorder, backgroundColor: colors.bgTop },
  railLine: { position: 'absolute', width: 1.4, backgroundColor: colors.glassBorder, left: 7.3 },
  railUp: { top: 0, height: '50%' },
  railDown: { bottom: 0, height: '50%' },

  heroRow: { flexDirection: 'row-reverse', alignItems: 'flex-end', marginTop: 2 },
  heroName: { color: colors.text, fontFamily: 'Amiri', fontSize: 48, marginTop: 2 },
  heroAt: { color: colors.primary, fontSize: 15, fontWeight: '600', marginTop: 2 },
  heroLbl: { color: colors.muted, fontSize: 11.5 },
  heroClock: { color: colors.text, fontSize: 34, fontVariant: ['tabular-nums'], fontWeight: '300' },

  band: { backgroundColor: colors.surface, borderRadius: 18, paddingVertical: 16, alignItems: 'center', borderWidth: 1, borderColor: colors.glassBorder },
  bandLbl: { color: colors.muted, fontSize: 11.5 },
  bandClock: { color: colors.text, fontSize: 40, fontVariant: ['tabular-nums'], fontWeight: '300', marginTop: 2 },
  bandAt: { color: colors.primary, fontSize: 12.5, marginTop: 2, fontWeight: '600' },

  strip: { flexDirection: 'row-reverse', borderWidth: 1, borderColor: colors.glassBorder, borderRadius: 12, overflow: 'hidden' },
  cell: { flex: 1, alignItems: 'center', paddingVertical: 10 },
  cellName: { color: colors.muted, fontSize: 11 },
  cellTime: { color: colors.text, fontSize: 12.5, fontVariant: ['tabular-nums'], marginTop: 4 },
  cellMark: { width: 14, height: 14, borderRadius: 7, borderWidth: 1.2, borderColor: colors.glassBorder, marginTop: 6, alignItems: 'center', justifyContent: 'center' },

  splitTop: { backgroundColor: colors.surface, borderRadius: 22, paddingTop: 16, paddingBottom: 18, paddingHorizontal: 16, alignItems: 'center', borderWidth: 1, borderColor: colors.glassBorder },
  splitHead: { alignItems: 'center', marginBottom: 10 },
  splitLogo: { color: colors.gold, fontFamily: 'Amiri', fontSize: 16 },
  splitDate: { color: colors.muted, fontSize: 12, marginTop: 2 },
  splitHijri: { color: colors.muted, fontSize: 10.5, marginTop: 1, opacity: 0.85 },
  splitLbl: { color: colors.muted, fontSize: 11.5, marginTop: 4 },
  splitName: { color: colors.text, fontFamily: 'Amiri', fontSize: 38, marginTop: 2 },
  splitClock: { color: colors.text, fontSize: 38, fontVariant: ['tabular-nums'], fontWeight: '300', marginTop: 4 },
  splitAt: { color: colors.gold, fontSize: 12.5, fontWeight: '700', marginTop: 6 },
  splitLeft: { color: colors.muted, fontSize: 11, marginTop: 4 },
  splitTick: { width: 40, height: 2, backgroundColor: colors.gold, marginTop: 12, borderRadius: 1 },
  splitBell: { position: 'absolute', top: 12, left: 12, padding: 4 },
  splitStrip: { flexDirection: 'row-reverse', marginTop: 12 },
  splitCell: { flex: 1, alignItems: 'center', paddingVertical: 8 },
  splitCellName: { color: colors.muted, fontSize: 11 },
  splitCellTime: { color: colors.text, fontSize: 12.5, fontVariant: ['tabular-nums'], marginTop: 4 },
  splitDone: { width: 4, height: 4, borderRadius: 2, backgroundColor: colors.primary, marginTop: 5 },
}));
