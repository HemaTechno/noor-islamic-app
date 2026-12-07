import { useTopPad } from '../components/ui';
import React, { useEffect, useMemo, useState } from 'react';
import { View, Text, StyleSheet, ActivityIndicator, ScrollView, TouchableOpacity } from 'react-native';
import { showDialog } from '../components/Dialog';
import { previewSound, cancelLock } from '../native';
import { onDoneSynced } from '../doneSync';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Screen, Glass } from '../components/Glass';
import { getCoords, getSavedCoords, Coords } from '../location';
import { schedulePrayerAlerts, reschedule, setLastCoords } from '../notifications';
import { computeDay, fmtTime, hijriText, PRAYER_NAMES, Day, streakStats } from '../prayer';
import { loadSettings, onSettings, PRAYER_KEYS, PrayerKey, Settings, updateSettings } from '../settings';
import { colors, lazyStyles } from '../theme';
import { BannerBoard, InboxModal, useRemote } from '../components/RemoteUI';
import { Icon, IconName, hasIcon } from '../components/Icon';
import { Flame } from '../components/Flame';

import { AyahShare } from '../components/AyahShare';
import { ayahOfDay } from '../dailyAyah';
const ICONS: Record<PrayerKey, IconName> = { fajr: 'sunrise', sunrise: 'sun', dhuhr: 'sun', asr: 'cloudSun', maghrib: 'sunset', isha: 'moon' };
const toAr = (n: number) => n.toLocaleString('ar-EG');

const dayKey = (d: Date) => `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;

/** Live countdown with its own clock, so the rest of the screen is not re-rendered every second. */
function Countdown({ target }: { target: Date }) {
  const [left, setLeft] = useState(() => Math.max(0, target.getTime() - Date.now()));
  useEffect(() => {
    setLeft(Math.max(0, target.getTime() - Date.now()));
    const t = setInterval(() => setLeft(Math.max(0, target.getTime() - Date.now())), 1000);
    return () => clearInterval(t);
  }, [target]);
  const p = (n: number) => String(n).padStart(2, '0');
  const cells = [
    { v: p(Math.floor(left / 3600000)), l: 'ساعة' },
    { v: p(Math.floor((left % 3600000) / 60000)), l: 'دقيقة' },
    { v: p(Math.floor((left % 60000) / 1000)), l: 'ثانية' },
  ];
  return (
    <View style={cd.row}>
      {cells.map((c, i) => (
        <React.Fragment key={c.l}>
          {i > 0 && <Text style={cd.sep}>:</Text>}
          <View style={cd.cell}>
            <Text style={cd.num} maxFontSizeMultiplier={1.1}>{c.v}</Text>
            <Text style={cd.lbl} maxFontSizeMultiplier={1.1}>{c.l}</Text>
          </View>
        </React.Fragment>
      ))}
    </View>
  );
}
const cd = StyleSheet.create({
  row: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'center', marginTop: 14, gap: 2 },
  cell: { flex: 1, alignItems: 'center', paddingVertical: 12, borderRadius: 18, backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  num: { color: colors.text, fontSize: 34, fontWeight: '600', fontVariant: ['tabular-nums'] },
  lbl: { color: colors.muted, fontSize: 11, marginTop: 2 },
  sep: { color: colors.muted, fontSize: 22, fontWeight: '700', marginHorizontal: 4 },
});

export default function PrayerScreen() {
  const topPad = useTopPad();
  const [coords, setCoords] = useState<Coords | null>(null);
  const [source, setSource] = useState('');
  const [st, setSt] = useState<Settings | null>(null);
  const [now, setNow] = useState(new Date());
  const [done, setDone] = useState<Record<string, boolean>>({});
  const ayah = useMemo(() => ayahOfDay(), []);
  const [shareOpen, setShareOpen] = useState(false);
  const likeKey = 'ayah-like-' + new Date().toDateString();
  const [liked, setLiked] = useState(false);
  useEffect(() => { AsyncStorage.getItem(likeKey).then((v) => setLiked(v === '1')).catch(() => {}); }, []);
  const toggleLike = () => { const n = !liked; setLiked(n); AsyncStorage.setItem(likeKey, n ? '1' : '0').catch(() => {}); };
  const { cfg, unseen, clearUnseen } = useRemote();
  const [inbox, setInbox] = useState(false);

  useEffect(() => {
    (async () => {
      // First frame: the saved place and the cached settings only, so the screen paints at once.
      // GPS, city lookup and alarm scheduling follow in the background.
      const saved = await getSavedCoords();
      setCoords(saved.coords);
      setSource(saved.source);
      setSt(await loadSettings());
      AsyncStorage.getItem('prayer-done').then((raw) => { if (raw) setDone(JSON.parse(raw)); }).catch(() => {});
      setTimeout(async () => {
        let c = saved.coords;
        try {
          const g = await getCoords();
          c = g.coords;
          setCoords(g.coords);
          setSource(g.source);
        } catch {}
        try { setLastCoords(c); await schedulePrayerAlerts(c); } catch {}
      }, 300);
    })();
    const off = onSettings(setSt);
    const offDone = onDoneSynced(async () => { try { const r = await AsyncStorage.getItem('prayer-done'); if (r) setDone(JSON.parse(r)); } catch {} });
    const t = setInterval(() => setNow(new Date()), 30000);
    return () => { clearInterval(t); off(); offDone(); };
  }, []);

  const streakInfo = useMemo(() => streakStats(done), [done]);

  if (!coords || !st) return <Screen><View style={s.center}><ActivityIndicator color={colors.gold} size="large" /></View></Screen>;

  const today = computeDay(coords, now, st);
  let next: PrayerKey | null = PRAYER_KEYS.find((k) => today[k].getTime() > now.getTime()) || null;
  let nextTime: Date;
  let prevTime: Date;
  if (next) {
    nextTime = today[next];
    const i = PRAYER_KEYS.indexOf(next);
    if (i > 0) prevTime = today[PRAYER_KEYS[i - 1]];
    else { const y = new Date(now); y.setDate(y.getDate() - 1); prevTime = computeDay(coords, y, st).isha; }
  } else {
    const tomorrow = new Date(now); tomorrow.setDate(now.getDate() + 1);
    nextTime = computeDay(coords, tomorrow, st).fajr;
    next = 'fajr';
    prevTime = today.isha;
  }
  const progress = Math.min(1, Math.max(0, (now.getTime() - prevTime.getTime()) / Math.max(1, nextTime.getTime() - prevTime.getTime())));
  const city = '';

  const toggleAlert = async (k: PrayerKey) => {
    await updateSettings((x) => { x.alert[k] = !x.alert[k]; });
    reschedule();
  };
  const toggleDone = async (k: PrayerKey) => {
    const key = `${dayKey(now)}-${k}`;
    const apply = async () => {
      const nd = { ...done, [key]: !done[key] };
      setDone(nd);
      await AsyncStorage.setItem('prayer-done', JSON.stringify(nd));
      if (!done[key]) { try { previewSound('success'); } catch {} try { cancelLock(k); } catch {} }
      reschedule();
    };
    if (done[key]) { apply(); return; }
    if (Date.now() < today[k].getTime()) {
      showDialog({
        title: 'لم يحن وقت الصلاة بعد',
        body: `تقدر تأكد صلاة ${PRAYER_NAMES[k]} بعد الأذان الساعة ${fmtTime(today[k])}.`,
        icon: 'clock',
        buttons: [{ text: 'تمام', style: 'primary' }],
      });
      return;
    }
    showDialog({
      title: `صلاة ${PRAYER_NAMES[k]}`,
      body: 'هل صلّيتها فعلاً؟ السلسلة بتحسب الصلوات الخمس كاملة.',
      icon: 'mosque',
      buttons: [
        { text: 'نعم، صلّيتها', style: 'primary', onPress: apply },
        { text: 'لسه', style: 'ghost' },
      ],
    });
  };

  const doneCount = streakInfo.doneToday;

  const Row = ({ k }: { k: PrayerKey }) => {
    const isNext = next === k;
    const isDone = !!done[`${dayKey(now)}-${k}`];
    const locked = !isDone && Date.now() < today[k].getTime();
    return (
      <View style={[s.row, isNext && { backgroundColor: colors.primary + '30', borderRadius: 18 }]}>
        <TouchableOpacity onPress={() => toggleAlert(k)} hitSlop={10} style={s.bell}>
          <Icon name={st.alert[k] && st.alertsOn ? 'bell' : 'bellOff'} size={21} color={st.alert[k] && st.alertsOn ? colors.text : colors.muted} />
        </TouchableOpacity>
        <Text style={s.time}>{fmtTime(today[k])}</Text>
        <View style={{ flex: 1 }} />
        {k !== 'sunrise' && (
          <TouchableOpacity onPress={() => toggleDone(k)} hitSlop={10}
            style={[s.check, isDone && { backgroundColor: colors.primary, borderColor: colors.primary }, locked && { borderColor: 'rgba(128,128,128,0.28)', opacity: 0.7 }]}>
            {isDone ? <Icon name="check" size={16} color="#fff" stroke={2.4} /> : (locked ? <Icon name="lock" size={13} color={colors.muted} /> : null)}
          </TouchableOpacity>
        )}
        <Text style={[s.name, isNext && { color: colors.gold }, locked && !isNext && { color: colors.muted }]}>{PRAYER_NAMES[k]}</Text>
        <View style={{ marginLeft: 8 }}><Icon name={ICONS[k]} size={22} color={isNext ? colors.gold : colors.muted} /></View>
      </View>
    );
  };

  return (
    <Screen>
      <ScrollView contentContainerStyle={[s.container, { paddingTop: topPad }]}>
        <View style={s.headRow}>
          <View style={{ flex: 1, alignItems: 'flex-end' }}>
            <Text style={s.headLbl}>الصلاة القادمة</Text>
            <Text style={s.headName} maxFontSizeMultiplier={1.15}>{PRAYER_NAMES[next]}</Text>
          </View>
          <TouchableOpacity onPress={() => { setInbox(true); clearUnseen(); }} hitSlop={10} style={s.bellBtn}>
            <Icon name="bell" size={22} />
            {unseen.length > 0 && <View style={s.dot}><Text style={{ color: '#fff', fontSize: 10 }}>{unseen.length}</Text></View>}
          </TouchableOpacity>
        </View>
        <Countdown target={nextTime} />
        <Text style={s.cdAt}>الأذان {fmtTime(nextTime)}</Text>
        <View style={s.bar}><View style={[s.barFill, { width: `${Math.round(progress * 100)}%` }]} /></View>
        <Text style={s.date}>{hijriText(now, true)}  •  {now.toLocaleDateString('ar-EG', { day: 'numeric', month: 'long', year: 'numeric' })}</Text>
        {source !== 'gps' && <Text style={s.muted}>{source === 'saved' ? 'آخر موقع محفوظ' : 'الموقع غير متاح، تم استخدام القاهرة'}</Text>}

        <View style={{ height: 14 }} />
        <BannerBoard banners={cfg.banners || []} />
        <Glass style={{ marginBottom: 12, paddingVertical: 8 }}>
          {(['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] as PrayerKey[]).map((k, i) => (<React.Fragment key={k}>{i > 0 && <View style={s.sep} />}<Row k={k} /></React.Fragment>))}
        </Glass>
        <Glass style={{ marginBottom: 12, paddingVertical: 8 }}>
          <Row k="sunrise" />
          <View style={s.sep} />
          <View style={s.night}>
            <View style={s.nightItem}><Text style={s.muted2}>الثلث الأخير</Text><Text style={s.nightTime}>{fmtTime(today.lastThird)}</Text></View>
            <View style={s.nightItem}><Text style={s.muted2}>منتصف الليل</Text><Text style={s.nightTime}>{fmtTime(today.midnight)}</Text></View>
          </View>
        </Glass>

        <Glass strong style={{ marginBottom: 12 }}>
          <View style={s.cardHead}>
            <Flame size={22} lit={streakInfo.cur > 0} />
            <Text style={[s.cardTitle, { marginBottom: 0 }]}>سلسلة الصلوات</Text>
          </View>
          <View style={s.streakRow}>
            <View style={s.streakBox}>
              <View style={s.streakTop}>
                <Flame size={34} lit={streakInfo.cur > 0} />
                <Text style={[s.streakNum, { color: streakInfo.cur > 0 ? '#FFB02E' : colors.muted }]}>{toAr(streakInfo.cur)}</Text>
              </View>
              <Text style={s.streakLbl}>يوم متتالي</Text>
            </View>
            <View style={s.streakDivider} />
            <View style={s.streakBox}>
              <View style={s.streakTop}>
                <Icon name="star" size={20} color={colors.text} />
                <Text style={[s.streakNum, { color: colors.text }]}>{toAr(streakInfo.best)}</Text>
              </View>
              <Text style={s.streakLbl}>أفضل سلسلة</Text>
            </View>
            <View style={s.streakDivider} />
            <View style={s.streakBox}>
              <View style={s.streakTop}>
                <Icon name="checkCircle" size={20} color={colors.text} />
                <Text style={[s.streakNum, { color: colors.text }]}>{toAr(doneCount)}/٥</Text>
              </View>
              <Text style={s.streakLbl}>صلوات اليوم</Text>
            </View>
          </View>
          {(() => {
            const MS = [3, 7, 14, 30, 60, 100, 365];
            const got = [...MS].reverse().find((m) => streakInfo.best >= m);
            const nxt = MS.find((m) => m > streakInfo.cur);
            return (
              <View style={s.badgeRow}>
                <View style={[s.badge, !got && { opacity: 0.45 }]}>
                  <Icon name="sparkles" size={14} color={colors.gold} />
                  <Text style={s.badgeTxt}>{got ? `وسام ${toAr(got)} يوم` : 'لسه مفيش وسام'}</Text>
                </View>
                {!!nxt && <Text style={s.badgeNext}>{`باقي ${toAr(nxt - streakInfo.cur)} يوم على وسام ${toAr(nxt)}`}</Text>}
              </View>
            );
          })()}
          <View style={s.week}>
            {streakInfo.week.map((d, i) => (
              <View key={i} style={s.weekItem}>
                <View style={[s.weekDot, d.full && { backgroundColor: colors.primary, borderColor: colors.primary }, !d.full && d.count > 0 && { borderColor: colors.gold }, d.today && { borderWidth: 2 }]}>
                  {d.full
                    ? <Icon name="check" size={12} color="#fff" stroke={2.6} />
                    : <Text style={{ color: d.count > 0 ? colors.gold : colors.muted, fontSize: 10 }}>{toAr(d.count)}</Text>}
                </View>
                <Text style={[s.weekLbl, d.today && { color: colors.text }]} maxFontSizeMultiplier={1.1}>{d.label}</Text>
              </View>
            ))}
          </View>
          <Text style={[s.muted2, { marginTop: 10 }]}>{streakInfo.cur > 0 ? `كمّل ${toAr(5 - doneCount)} كمان النهاردة عشان السلسلة تكمل` : 'علّم على الصلوات الخمس بعد ما تصلّيها عشان تبدأ سلسلتك'}</Text>
        </Glass>

        <Glass strong style={{ marginBottom: 12 }}>
          <View style={{ flexDirection: 'row-reverse', gap: 12 }}>
            <View style={{ alignItems: 'center' }}>
              <View style={s.thAvatar}><Icon name="moon" size={20} color={colors.gold} /></View>
              <View style={s.thLine} />
            </View>
            <View style={{ flex: 1 }}>
              <View style={{ flexDirection: 'row-reverse', alignItems: 'center', gap: 6 }}>
                <Text style={s.thName}>بصيرة</Text>
                <Icon name="checkCircle" size={14} color={colors.primary} />
                <Text style={s.thMeta}>· آية اليوم</Text>
              </View>
              <Text style={s.thText}>{ayah.text}</Text>
              <Text style={s.thRef}>{ayah.ref}</Text>
              <Text style={s.thMeaning}>{ayah.meaning}</Text>
              <View style={s.thActions}>
                <TouchableOpacity onPress={toggleLike} activeOpacity={0.7} hitSlop={10} style={s.thAct}>
                  <Icon name="heart" size={21} color={liked ? '#F0506E' : colors.muted} />
                  <Text style={[s.thCount, liked && { color: '#F0506E' }]}>{liked ? toAr(1) : ''}</Text>
                </TouchableOpacity>
                <TouchableOpacity onPress={() => setShareOpen(true)} activeOpacity={0.7} hitSlop={10} style={s.thAct}>
                  <Icon name="arrowUpRight" size={21} color={colors.muted} />
                  <Text style={s.thCount}>مشاركة</Text>
                </TouchableOpacity>
              </View>
            </View>
          </View>
        </Glass>
        <AyahShare visible={shareOpen} onClose={() => setShareOpen(false)} text={ayah.text} refText={ayah.ref} />
      </ScrollView>
      <InboxModal visible={inbox} onClose={() => setInbox(false)} items={cfg.announcements || []} />
    </Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { padding: 20, paddingTop: 56, paddingBottom: 150 },
  dot: { position: 'absolute', top: -4, right: -6, minWidth: 16, height: 16, borderRadius: 8, backgroundColor: '#E5484D', alignItems: 'center', justifyContent: 'center' },
  center: { flex: 1, justifyContent: 'center' },
  headRow: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', gap: 12 },
  headLbl: { color: colors.muted, fontSize: 13, textAlign: 'right' },
  headName: { color: colors.text, fontSize: 30, fontWeight: '700', textAlign: 'right', marginTop: 2 },
  bellBtn: { width: 42, height: 42, borderRadius: 21, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  cdAt: { color: colors.muted, fontSize: 13, textAlign: 'center', marginTop: 10 },
  date: { color: colors.muted, textAlign: 'right', marginTop: 10, fontSize: 14 },
  muted: { color: colors.muted, textAlign: 'right', marginTop: 4 },
  muted2: { color: colors.muted, fontSize: 13, textAlign: 'right' },
  bar: { height: 6, alignSelf: 'stretch', marginTop: 12, borderRadius: 3, backgroundColor: 'rgba(128,128,128,0.25)', overflow: 'hidden' },
  barFill: { height: 6, backgroundColor: colors.primary, alignSelf: 'flex-end' },
  row: { flexDirection: 'row-reverse', alignItems: 'center', paddingVertical: 14, paddingHorizontal: 10 },
  sep: { height: 1, backgroundColor: 'rgba(128,128,128,0.2)', marginHorizontal: 10 },
  name: { color: colors.text, fontSize: 19, marginRight: 4 },
  time: { color: colors.text, fontSize: 17, minWidth: 90, textAlign: 'left', fontVariant: ['tabular-nums'] },
  bell: { paddingRight: 12 },
  check: { width: 26, height: 26, borderRadius: 13, borderWidth: 2, borderColor: 'rgba(128,128,128,0.5)', alignItems: 'center', justifyContent: 'center', marginLeft: 12 },
  night: { flexDirection: 'row-reverse', paddingVertical: 12, paddingHorizontal: 10 },
  nightItem: { flex: 1, alignItems: 'center' },
  nightTime: { color: colors.gold, fontSize: 17, marginTop: 4 },
  cardTitle: { color: colors.text, fontSize: 17, textAlign: 'right', fontWeight: '600', marginBottom: 6 },
  cardHead: { flexDirection: 'row-reverse', alignItems: 'center', gap: 8, marginBottom: 8 },
  badgeRow: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', marginTop: 14 },
  badge: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6, paddingHorizontal: 12, paddingVertical: 6, borderRadius: 14, borderWidth: 1, borderColor: colors.gold },
  badgeTxt: { color: colors.gold, fontSize: 12, fontWeight: '600' },
  badgeNext: { color: colors.muted, fontSize: 11 },
  streakRow: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', marginTop: 4 },
  streakBox: { flex: 1, alignItems: 'center' },
  streakTop: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6 },
  streakNum: { fontSize: 24, fontWeight: '700', fontVariant: ['tabular-nums'] },
  streakLbl: { color: colors.muted, fontSize: 12, marginTop: 2 },
  streakDivider: { width: 1, height: 34, backgroundColor: 'rgba(128,128,128,0.22)' },
  week: { flexDirection: 'row-reverse', justifyContent: 'space-between', marginTop: 14, paddingHorizontal: 4 },
  weekItem: { alignItems: 'center', gap: 4 },
  weekDot: { width: 28, height: 28, borderRadius: 14, borderWidth: 1, borderColor: 'rgba(128,128,128,0.28)', alignItems: 'center', justifyContent: 'center' },
  weekLbl: { color: colors.muted, fontSize: 11 },
  thAvatar: { width: 40, height: 40, borderRadius: 20, borderWidth: 1, borderColor: colors.gold + '88', backgroundColor: 'rgba(255,255,255,0.06)', alignItems: 'center', justifyContent: 'center' },
  thLine: { flex: 1, width: 2, borderRadius: 1, backgroundColor: 'rgba(128,128,128,0.25)', marginTop: 8, minHeight: 20 },
  thName: { color: colors.text, fontSize: 15, fontWeight: '700' },
  thMeta: { color: colors.muted, fontSize: 13 },
  thText: { color: colors.text, fontSize: 20, lineHeight: 38, textAlign: 'right', marginTop: 8 },
  thRef: { color: colors.muted, fontSize: 13, textAlign: 'right', marginTop: 4 },
  thMeaning: { color: colors.muted, fontSize: 13, lineHeight: 24, textAlign: 'right', marginTop: 8, opacity: 0.95 },
  thActions: { flexDirection: 'row-reverse', alignItems: 'center', gap: 22, marginTop: 12 },
  thAct: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6 },
  thCount: { color: colors.muted, fontSize: 13 },
  ayah: { color: colors.text, fontSize: 22, lineHeight: 40, textAlign: 'center', marginVertical: 10 },
}));
