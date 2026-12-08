import React, { useCallback, useEffect, useRef, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet, AppState, Modal, ScrollView, ActivityIndicator } from 'react-native';
import * as Notifications from 'expo-notifications';
import * as Location from 'expo-location';
import { Icon, IconName } from './Icon';
import { colors, lazyStyles } from '../theme';
import { canScheduleExact, hasDndAccess, isIgnoringBattery, openBatterySettings, openDndSettings, openExactAlarmSettings, openNotificationSettings, openAppDetails } from '../native';
import { tryAutoRestore } from '../backup';
import { reschedule } from '../notifications';
import { refreshWidgets } from '../native';
import { showAutostartGuide } from '../autostartGuide';

/**
 * Blocking permission gate.
 *
 * The app does not reach its screens until every permission it actually needs is granted.
 * There is no skip and no "بعدين": Android will not deliver the adhan, the reminders or the
 * widget updates without these, so a half-granted app is a broken app that looks fine.
 *
 * The state is read fresh every time the app comes to the foreground, so a permission that is
 * revoked later brings the gate straight back instead of failing silently in the background.
 */

/** Settings can bring this screen back on demand. */
let forced = false;
const subs = new Set<() => void>();
export function openPermissionsScreen() { forced = true; subs.forEach((f) => f()); }

/** The five checks, read once, shared by the gate and the settings row. */
async function readFlags() {
  let notifOk = false; let notifAsk = true;
  let locOk = false; let locAsk = true;
  try {
    const p = await Notifications.getPermissionsAsync();
    notifOk = !!p.granted;
    notifAsk = (p as any).canAskAgain !== false;
  } catch {}
  try {
    const p = await Location.getForegroundPermissionsAsync();
    locOk = !!p.granted;
    locAsk = (p as any).canAskAgain !== false;
  } catch {}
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

export function PermissionsGate() {
  const [rows, setRows] = useState<Row[]>([]);
  const [checked, setChecked] = useState(false);
  const [busy, setBusy] = useState(false);
  const [manual, setManual] = useState(false);
  const restoring = useRef(false);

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

  // Everything granted: the gate is gone for good, and the backup restore can run once.
  // Until the first read comes back the app stays behind the gate: it must never be possible to
  // reach the screens before we know the state of every permission.
  const visible = !checked || !allOk || manual;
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

  const askAll = async () => {
    if (busy) return;
    setBusy(true);
    for (const r of missing) {
      if (!r.ask) continue;
      await r.ask();
    }
    setBusy(false);
    await build();
  };

  const openFirstMissing = () => {
    const r = missing.find((x) => !x.ask);
    if (r) r.open();
  };

  if (!visible) return null;

  if (!checked) return (
    <Modal visible transparent={false} animationType="fade" onRequestClose={() => {}}>
      <View style={[s.root, { alignItems: 'center', justifyContent: 'center' }]}>
        <View style={s.badge}><Icon name="bell" size={30} color={colors.gold} /></View>
        <ActivityIndicator color={colors.gold} style={{ marginTop: 8 }} />
      </View>
    </Modal>
  );

  const askable = missing.some((r) => !!r.ask);
  const toSettings = missing.filter((r) => !r.ask);
  const primary = askable ? askAll : openFirstMissing;
  const primaryLabel = busy ? 'ثانية…' : askable ? 'سماح للكل' : toSettings.length === 1 ? `افتح ${toSettings[0].openLabel}` : 'افتح الإعدادات';

  return (
    <Modal visible transparent={false} animationType="fade" onRequestClose={() => {}}>
      <View style={s.root}>
        <ScrollView contentContainerStyle={s.scroll} showsVerticalScrollIndicator={false}>
          <View style={s.badge}><Icon name="bell" size={30} color={colors.gold} /></View>
          <Text style={s.title}>صلاحيات بصيرة</Text>
          <Text style={s.body}>
            التطبيق مش بيفتح غير لما الصلاحيات دي كلها تبقى مفتوحة. من غيرها الأذان والمواقيت مش بيشتغلوا صح،
            وإحنا مش عايزين تطبيق شكله شغال وهو مش شغال.
          </Text>

          {required.map((r) => (
            <View key={r.id} style={[s.row, r.ok && s.rowOk]}>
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
                <TouchableOpacity activeOpacity={0.8} onPress={() => { if (r.ask) { r.ask().then(() => build()); } else { r.open(); } }} style={s.optBtn}>
                  <Text style={s.optTxt}>{r.ask ? 'سماح' : 'افتح'}</Text>
                </TouchableOpacity>
              )}
            </View>
          ))}

          {!allOk && (
            <TouchableOpacity style={[s.done, busy && { opacity: 0.6 }]} activeOpacity={0.85} onPress={primary} disabled={busy}>
              <Text style={s.doneTxt}>{primaryLabel}</Text>
            </TouchableOpacity>
          )}

          {!allOk && (
            <TouchableOpacity style={s.check} activeOpacity={0.7} onPress={() => { build(); }}>
              <Text style={s.checkTxt}>رجعت من الإعدادات؟ دوس هنا للتأكيد</Text>
            </TouchableOpacity>
          )}

          {!!allOk && manual && (
            <TouchableOpacity style={s.done} activeOpacity={0.85} onPress={() => { setManual(false); }}>
              <Text style={s.doneTxt}>تمام، كله مفتوح</Text>
            </TouchableOpacity>
          )}

          <View style={s.extra}>
            <TouchableOpacity style={s.extraRow} activeOpacity={0.8} onPress={showAutostartGuide}>
              <Icon name="repeat" size={16} color={colors.muted} />
              <Text style={s.extraTxt}>دليل التشغيل التلقائي (شاومي، أوبو، فيفو، هواوي)</Text>
            </TouchableOpacity>
            <Text style={s.note}>
              التشغيل التلقائي مش إلزامي، ومفيش طريقة نقراه بيها، فبنوريك الخطوات بس. باقي الصلاحيات فوق لازم تتفتح.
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
  row: { flexDirection: 'row-reverse', alignItems: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, borderRadius: 18, padding: 13, marginBottom: 10, gap: 10 },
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
  check: { alignItems: 'center', paddingVertical: 13 },
  checkTxt: { color: colors.muted, fontSize: 13, textDecorationLine: 'underline' },
  extra: { marginTop: 18, paddingTop: 16, borderTopWidth: 1, borderTopColor: colors.glassBorder },
  extraRow: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'center', gap: 7, paddingVertical: 6 },
  extraTxt: { color: colors.muted, fontSize: 12.5 },
  note: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 6, lineHeight: 17 },
}));
