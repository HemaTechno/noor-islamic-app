import React, { useCallback, useEffect, useRef, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet, AppState, Modal, ScrollView, ActivityIndicator } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Notifications from 'expo-notifications';
import * as Location from 'expo-location';
import { Icon, IconName } from './Icon';
import { colors, lazyStyles } from '../theme';
import { canScheduleExact, hasDndAccess, isIgnoringBattery, openBatterySettings, openDndSettings, openExactAlarmSettings, openNotificationSettings, openAppDetails } from '../native';
import { tryAutoRestore } from '../backup';
import { reschedule } from '../notifications';
import { refreshWidgets } from '../native';
import { showAutostartGuide } from '../autostartGuide';
import { useOverlaySlot } from './overlay';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

/**
 * Blocking permission gate.
 *
 * The app does not reach its screens until the permissions it needs are granted, because Android
 * will not deliver the adhan, the reminders or the widget updates without them.
 *
 * Two rules this screen has to keep on every phone:
 *  - nothing here may hang or do nothing. Every native ask has a deadline, and every tap ends in
 *    something the person can see: the system dialog, the app's own page in the phone settings, or
 *    a line on screen saying what is still closed and how to open it by hand.
 *  - there is always a way in. If the phone refuses to grant a permission from inside the app, the
 *    person can go in with the missing ones spelled out, and fix them later from the settings row.
 *
 * The state is read fresh every time the app comes to the foreground, so a permission that is
 * revoked later brings the gate straight back instead of failing silently in the background.
 */

/** Set once the person chose to go in with permissions still closed. */
const BYPASS = 'gate-bypass-v1';
/** No native call on this screen is allowed to hang the button. */
const within = <T,>(p: Promise<T>, ms: number, fallback: T): Promise<T> =>
  Promise.race([p.catch(() => fallback), new Promise<T>((res) => { setTimeout(() => res(fallback), ms); })]);

/** Settings can bring this screen back on demand. */
let forced = false;
const subs = new Set<() => void>();
export function openPermissionsScreen() { forced = true; subs.forEach((f) => f()); }

/** The five checks, read once, shared by the gate and the settings row. */
async function readFlags() {
  let notifOk = false; let notifAsk = true;
  let locOk = false; let locAsk = true;
  const np: any = await within(Notifications.getPermissionsAsync() as any, 6000, null);
  if (np) { notifOk = !!np.granted; notifAsk = np.canAskAgain !== false; }
  const lp: any = await within(Location.getForegroundPermissionsAsync() as any, 6000, null);
  if (lp) { locOk = !!lp.granted; locAsk = lp.canAskAgain !== false; }
  let exact = false; let battery = false; let dnd = false;
  try { exact = canScheduleExact(); } catch {}
  try { battery = isIgnoringBattery(); } catch {}
  try { dnd = hasDndAccess(); } catch {}
  return { notifOk, notifAsk, locOk, locAsk, exact, battery, dnd };
}

export type PermStatus = { ok: number; total: number; missing: string[] };

/** What the settings row shows: how many of the five are open, and the first one that is not. */
export async function permissionStatus(): Promise<PermStatus> {
  const f = await readFlags();
  const rows: [string, boolean][] = [
    ['الإشعارات', f.notifOk],
    ['الموقع', f.locOk],
    ['المنبهات الدقيقة', f.exact],
    ['تشغيل في الخلفية', f.battery],
    ['عدم الإزعاج', f.dnd],
  ];
  const missing = rows.filter(([, ok]) => !ok).map(([t]) => t);
  return { ok: rows.length - missing.length, total: rows.length, missing };
}

type Row = {
  id: string;
  title: string;
  why: string;
  icon: IconName;
  ok: boolean;
  /** Android can still show its own dialog for this one. Absent = only the phone's settings can change it. */
  ask?: () => Promise<boolean>;
  open: () => void;
  openLabel: string;
};

const MANUAL = 'إعدادات الموبايل › التطبيقات › بصيرة';

export function PermissionsGate() {
  const [rows, setRows] = useState<Row[]>([]);
  const [checked, setChecked] = useState(false);
  const [busy, setBusy] = useState(false);
  const [manual, setManual] = useState(false);
  const [note, setNote] = useState('');
  const [confirm, setConfirm] = useState(false);
  const [bypassed, setBypassed] = useState(false);
  const [rowNote, setRowNote] = useState<Record<string, string>>({});
  const insets = useSafeAreaInsets();
  const restoring = useRef(false);

  useEffect(() => { AsyncStorage.getItem(BYPASS).then((v) => setBypassed(v === '1')).catch(() => {}); }, []);

  const build = useCallback(async () => {
    const { notifOk, notifAsk, locOk, locAsk, exact, battery, dnd } = await readFlags();

    const next: Row[] = [
      {
        id: 'notif', icon: 'bell', title: 'الإشعارات', ok: notifOk,
        why: 'الأذان والتذكيرات والأذكار بتوصل عن طريقها. من غيرها التطبيق ساكت.',
        ask: notifAsk ? async () => { try { const r = await Notifications.requestPermissionsAsync(); return !!r.granted; } catch { return false; } } : undefined,
        open: openNotificationSettings, openLabel: 'إعدادات الإشعارات',
      },
      {
        id: 'loc', icon: 'location', title: 'الموقع', ok: locOk,
        why: 'لحساب المواقيت واتجاه القبلة لمكانك انت، مش لمكان ثابت.',
        ask: locAsk ? async () => { try { const r = await Location.requestForegroundPermissionsAsync(); return !!r.granted; } catch { return false; } } : undefined,
        open: openAppDetails, openLabel: 'إعدادات التطبيق',
      },
      {
        id: 'exact', icon: 'clock', title: 'المنبّهات الدقيقة', ok: exact,
        why: 'عشان الأذان يضرب في ثانيته. من غيرها أندرويد بيأخّره دقايق.',
        open: openExactAlarmSettings, openLabel: 'افتح الإعداد',
      },
      {
        id: 'battery', icon: 'leaf', title: 'تشغيل في الخلفية', ok: battery,
        why: 'استثناء من توفير البطارية، وإلا النظام بيوقف التطبيق ومايجيبش الأذان.',
        open: openBatterySettings, openLabel: 'افتح الإعداد',
      },
      {
        id: 'dnd', icon: 'moon', title: 'عدم الإزعاج', ok: dnd,
        why: 'عشان صوت الأذان يعدّي الوضع الصامت. التطبيق مش بيغيّر إعدادات موبايلك، بياخد الإذن بس.',
        open: openDndSettings, openLabel: 'افتح الإعداد',
      },
    ];
    setRows(next);
    setChecked(true);
    return next;
  }, []);

  const check = useCallback(async () => {
    if (forced) { forced = false; setManual(true); }
    await build();
  }, [build]);

  useEffect(() => {
    check();
    const sub = AppState.addEventListener('change', (v) => { if (v === 'active') { setTimeout(() => { check(); }, 250); } });
    const f = () => { check(); };
    subs.add(f);
    return () => { sub.remove(); subs.delete(f); };
  }, [check]);

  const required = rows.filter((r) => r.id !== 'auto');
  const missing = required.filter((r) => !r.ok);
  const allOk = checked && required.length > 0 && missing.length === 0;

  // Until the first read comes back the app stays behind the gate: it must never be possible to
  // reach the screens before we know the state of every permission.
  const visible = !checked || manual || (!allOk && !bypassed);
  const slot = useOverlaySlot('gate', visible);

  useEffect(() => {
    if (!allOk || restoring.current) return;
    restoring.current = true;
    // Permissions that were granted after the alarms were armed (exact alarms, battery) only take
    // effect on the next schedule pass, so the alarms and the cards are re-armed the moment the
    // gate clears instead of waiting for the next settings change.
    try { reschedule(); } catch {}
    try { refreshWidgets(); } catch {}
    try { tryAutoRestore(true); } catch {}
  }, [allOk]);

  /** Opens the phone's page for this permission and says so on screen, because the native call
   *  swallows its own errors and a tap that shows nothing is the bug we are fixing. */
  const say = (id: string, text: string) => setRowNote((m) => ({ ...m, [id]: text }));

  const openFeedback = (r: Row) => {
    say(r.id, 'بنحاول نفتح صفحة الإعدادات…');
    setNote('لو الصفحة مفتحتش، افتحها بنفسك: ' + MANUAL);
    try { r.open(); } catch {
      say(r.id, 'مش عارفين نفتحها من التطبيق. افتحها بنفسك: ' + MANUAL);
      return;
    }
    setTimeout(() => {
      if (AppState.currentState === 'active') say(r.id, 'الصفحة مفتحتش على الموبايل ده. افتحها بنفسك: ' + MANUAL);
      else say(r.id, 'لما ترجع من الإعدادات الصلاحية بتتقري لوحدها.');
    }, 1800);
  };

  const stillLine = (still: Row[]) => 'لسه محتاج: ' + still.map((r) => r.title).join('، ');

  /** Asks for one permission; if the system refuses to show its dialog, goes to the settings page. */
  const askRow = async (r: Row): Promise<Row[]> => {
    if (!r.ask) { openFeedback(r); return missing; }
    setNote('بنطلب الإذن من النظام…');
    const ok = await within(r.ask(), 20000, false);
    const next = await build();
    const still = next.filter((x) => !x.ok);
    if (!still.length) { setNote(''); say(r.id, 'اتفتحت ✓'); return still; }
    if (!ok) {
      openFeedback(r);
      setNote('النظام مردّش يظهر نافذة الإذن، فتحنالك إعدادات الموبايل. ' + stillLine(still));
      return still;
    }
    setNote(stillLine(still));
    return still;
  };

  const askAll = async () => {
    if (busy) return;
    setConfirm(false);
    setBusy(true);
    setNote('بنطلب الإذن من النظام…');
    const refused: Row[] = [];
    for (const r of missing) {
      if (!r.ask) continue;
      const ok = await within(r.ask(), 20000, false);
      if (!ok) refused.push(r);
    }
    const next = await build();
    setBusy(false);
    const still = next.filter((r) => !r.ok);
    if (!still.length) { setNote(''); return; }
    if (refused.length) {
      // The system refused to show its own dialog (EMUI does this): go straight to the app's page in
      // the phone settings instead of leaving the button with nothing to show for itself.
      openFeedback(refused[0]);
      setNote('النظام مردّش يظهر نافذة الإذن، فتحنالك إعدادات الموبايل. ' + stillLine(still));
      return;
    }
    setNote(stillLine(still));
  };

  const pressRow = async (r: Row) => {
    if (busy) return;
    setConfirm(false);
    setBusy(true);
    await askRow(r);
    setBusy(false);
  };

  const enterAnyway = () => {
    AsyncStorage.setItem(BYPASS, '1').catch(() => {});
    setBypassed(true);
    setConfirm(false);
    setManual(false);
    setNote('');
    setRowNote({});
  };

  if (!slot) return null;

  if (!checked) return (
    <Modal visible transparent={false} animationType="fade" onRequestClose={() => {}}>
      <View style={[s.root, { alignItems: 'center', justifyContent: 'center' }]}>
        <View style={s.badge}><Icon name="bell" size={30} color={colors.gold} /></View>
        <ActivityIndicator color={colors.gold} style={{ marginTop: 8 }} />
      </View>
    </Modal>
  );

  const askable = missing.some((r) => !!r.ask);
  const primary = () => {
    if (busy) return;
    if (askable) { askAll(); return; }
    const r = missing.find((x) => !x.ask);
    if (r) openFeedback(r); else setNote('كله مفتوح.');
  };
  const primaryLabel = busy ? 'ثانية…' : askable ? 'سماح للكل' : missing.length === 1 ? `افتح ${missing[0].openLabel}` : 'افتح الإعدادات';

  const back = () => {
    if (confirm) { setConfirm(false); return; }
    if (manual) { setManual(false); return; }
    if (missing.length) { setConfirm(true); }
  };

  return (
    <Modal visible transparent={false} animationType="fade" onRequestClose={back}>
      <View style={s.root}>
        <ScrollView contentContainerStyle={[s.scroll, { paddingTop: insets.top + 26 }]} showsVerticalScrollIndicator={false}>
          <View style={s.badge}><Icon name="bell" size={30} color={colors.gold} /></View>
          <Text style={s.title}>صلاحيات بصيرة</Text>
          <Text style={s.body}>
            من غير الصلاحيات دي الأذان والمواقيت مش بيشتغلوا صح. الشاشة دي مش بتقفل عليك التطبيق:
            تقدر تدخل دلوقتي وتفتح أي صلاحية بعدين من الإعدادات › صلاحيات بصيرة.
          </Text>

          <TouchableOpacity style={s.enter} activeOpacity={0.85} onPress={enterAnyway}>
            <Text style={s.enterTxt}>دخلني على التطبيق</Text>
          </TouchableOpacity>

          {required.map((r) => (
            <View key={r.id} style={[s.rowBox, r.ok && s.rowOk]}>
              <View style={s.rowTop}>
                <View style={[s.dot, r.ok ? s.dotOk : s.dotOff]}>
                  {r.ok ? <Icon name="check" size={13} color={colors.bgTop} /> : <Icon name={r.icon} size={14} color={colors.gold} />}
                </View>
                <View style={{ flex: 1, alignItems: 'flex-end', paddingRight: 4 }}>
                  <Text style={s.rt}>{r.title}</Text>
                  <Text style={s.rs}>{r.why}</Text>
                </View>
                {r.ok ? (
                  <Text style={s.doneTag}>تم</Text>
                ) : (
                  <TouchableOpacity activeOpacity={0.45} disabled={busy} onPress={() => { pressRow(r); }} style={s.rowBtn}>
                    <Text style={s.rowBtnTxt}>{r.ask ? 'سماح' : 'افتح'}</Text>
                  </TouchableOpacity>
                )}
              </View>
              {!!rowNote[r.id] && <Text style={s.rowFb}>{rowNote[r.id]}</Text>}
            </View>
          ))}

          {!allOk && (
            <TouchableOpacity style={[s.done, busy && { opacity: 0.6 }]} activeOpacity={0.85} onPress={primary} disabled={busy}>
              <Text style={s.doneTxt}>{primaryLabel}</Text>
            </TouchableOpacity>
          )}

          {!!note && <Text style={s.status}>{note}</Text>}

          {!allOk && (
            <TouchableOpacity style={s.check} activeOpacity={0.7} onPress={() => { build(); setNote(''); }}>
              <Text style={s.checkTxt}>رجعت من الإعدادات؟ دوس هنا للتأكيد</Text>
            </TouchableOpacity>
          )}

          {!!allOk && manual && (
            <TouchableOpacity style={s.done} activeOpacity={0.85} onPress={() => { setManual(false); }}>
              <Text style={s.doneTxt}>تمام، كله مفتوح</Text>
            </TouchableOpacity>
          )}

          {!allOk && !confirm && (
            <TouchableOpacity style={s.soft} activeOpacity={0.8} onPress={() => { setConfirm(true); setNote(''); }}>
              <Text style={s.softTxt}>مش قادر تفتحها؟ ادخل من غيرها</Text>
            </TouchableOpacity>
          )}

          {!allOk && confirm && (
            <View style={s.warn}>
              <Text style={s.warnTitle}>لو دخلت من غيرها، ده اللي مش هيشتغل:</Text>
              {missing.map((r) => (
                <Text key={r.id} style={s.warnRow}>• {r.title}: {r.why}</Text>
              ))}
              <Text style={s.warnRow}>تقدر تفتحها بعدين من الإعدادات › صلاحيات بصيرة.</Text>
              <View style={s.warnBtns}>
                <TouchableOpacity style={[s.done, s.warnBtn]} activeOpacity={0.85} onPress={() => { setConfirm(false); }}>
                  <Text style={s.doneTxt}>رجوع</Text>
                </TouchableOpacity>
                <TouchableOpacity style={[s.done, s.warnBtn, s.warnBtnGhost]} activeOpacity={0.85} onPress={enterAnyway}>
                  <Text style={[s.doneTxt, { color: colors.gold }]}>ادخل كده</Text>
                </TouchableOpacity>
              </View>
            </View>
          )}

          <View style={s.extra}>
            <TouchableOpacity style={s.extraRow} activeOpacity={0.8} onPress={showAutostartGuide}>
              <Icon name="repeat" size={16} color={colors.muted} />
              <Text style={s.extraTxt}>دليل التشغيل التلقائي (شاومي، أوبو، فيفو، هواوي)</Text>
            </TouchableOpacity>
            <Text style={s.note}>
              التشغيل التلقائي مش إلزامي، ومفيش طريقة نقراه بيها، فبنوريك الخطوات بس.
            </Text>
          </View>
        </ScrollView>
      </View>
    </Modal>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  root: { flex: 1, backgroundColor: colors.bgTop },
  scroll: { padding: 22, paddingTop: 60, alignItems: 'stretch' },
  badge: { alignSelf: 'center', width: 68, height: 68, borderRadius: 34, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, marginBottom: 16 },
  title: { color: colors.text, fontSize: 22, fontWeight: '700', textAlign: 'center', marginBottom: 10 },
  body: { color: colors.muted, fontSize: 13.5, lineHeight: 22, textAlign: 'center', marginBottom: 20, writingDirection: 'rtl' },
  rowBox: { backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, borderRadius: 18, padding: 13, marginBottom: 10 },
  rowTop: { flexDirection: 'row-reverse', alignItems: 'center', gap: 10 },
  rowBtn: { minWidth: 74, height: 38, borderRadius: 13, borderWidth: 1.5, borderColor: colors.gold, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 12 },
  rowBtnDown: { backgroundColor: colors.gold + '33', borderColor: colors.gold },
  rowBtnTxt: { color: colors.gold, fontSize: 14, fontWeight: '700' },
  rowFb: { color: colors.gold, fontSize: 11.5, lineHeight: 18, textAlign: 'right', writingDirection: 'rtl', marginTop: 8 },
  enter: { backgroundColor: colors.primary, borderRadius: 18, paddingVertical: 15, alignItems: 'center', marginBottom: 16 },
  enterTxt: { color: colors.bgTop, fontSize: 16.5, fontWeight: '800' },
  rowOk: { borderColor: colors.primary + '55' },
  rt: { color: colors.text, fontSize: 15.5, fontWeight: '600' },
  rs: { color: colors.muted, fontSize: 11.5, marginTop: 4, textAlign: 'right', lineHeight: 18 },
  dot: { width: 26, height: 26, borderRadius: 13, borderWidth: 1, alignItems: 'center', justifyContent: 'center' },
  dotOk: { backgroundColor: colors.primary, borderColor: colors.primary },
  dotOff: { borderColor: colors.gold + '66', backgroundColor: colors.gold + '14' },
  doneTag: { color: colors.primary, fontSize: 12.5, fontWeight: '700', paddingHorizontal: 4 },
  optBtn: { paddingVertical: 8, paddingHorizontal: 6 },
  optTxt: { color: colors.gold, fontSize: 13.5, fontWeight: '700', textDecorationLine: 'underline' },
  done: { marginTop: 8, backgroundColor: colors.gold, paddingVertical: 15, borderRadius: 18, alignItems: 'center' },
  doneTxt: { color: colors.bgTop, fontSize: 16, fontWeight: '700' },
  status: { color: colors.gold, fontSize: 12.5, lineHeight: 20, textAlign: 'center', marginTop: 10, writingDirection: 'rtl' },
  check: { alignItems: 'center', paddingVertical: 13 },
  checkTxt: { color: colors.muted, fontSize: 13, textDecorationLine: 'underline' },
  soft: { alignItems: 'center', paddingVertical: 12, marginTop: 2 },
  softTxt: { color: colors.muted, fontSize: 13, textDecorationLine: 'underline' },
  warn: { marginTop: 10, backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.gold + '55', borderRadius: 18, padding: 14 },
  warnTitle: { color: colors.text, fontSize: 14.5, fontWeight: '700', textAlign: 'right', marginBottom: 8 },
  warnRow: { color: colors.muted, fontSize: 12, lineHeight: 20, textAlign: 'right', writingDirection: 'rtl', marginBottom: 4 },
  warnBtns: { flexDirection: 'row-reverse', gap: 10, marginTop: 8 },
  warnBtn: { flex: 1, marginTop: 0 },
  warnBtnGhost: { backgroundColor: 'transparent', borderWidth: 1, borderColor: colors.gold },
  extra: { marginTop: 18, paddingTop: 16, borderTopWidth: 1, borderTopColor: colors.glassBorder },
  extraRow: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'center', gap: 7, paddingVertical: 6 },
  extraTxt: { color: colors.muted, fontSize: 12.5 },
  note: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 6, lineHeight: 17 },
}));
