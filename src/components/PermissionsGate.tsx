import React, { useCallback, useEffect, useRef, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet, AppState, Modal, ScrollView } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Notifications from 'expo-notifications';
import * as Location from 'expo-location';
import { Icon } from './Icon';
import { colors, lazyStyles } from '../theme';
import { canScheduleExact, hasDndAccess, isIgnoringBattery, openBatterySettings, openDndSettings, openExactAlarmSettings, openNotificationSettings, openAppDetails } from '../native';
import { tryAutoRestore } from '../backup';
import { showAutostartGuide } from '../autostartGuide';

// v2: the screen was rewritten, so everyone sees it once more, including people whose
// phone already carries the old "we asked" flag.
const KEY = 'perms-v2';

/** Settings can bring this screen back at any time. */
let forced = false;
const subs = new Set<() => void>();
export function openPermissionsScreen() { forced = true; subs.forEach((f) => f()); }

type Row = {
  id: string;
  title: string;
  sub: string;
  ok: boolean;
  /** asked for, but the phone may never report it as on (battery on some brands) */
  warn?: boolean;
  optional?: boolean;
  act?: () => void;
};

/**
 * One screen, once. "سماح للكل" asks everything Android can ask from inside the app,
 * then closes and records that we asked. Anything that can only be switched on in the
 * phone's own settings gets its own "افتح" button next to the row, so nothing looks
 * broken and nothing jumps the user into settings on its own.
 */
export function PermissionsGate() {
  const [show, setShow] = useState(false);
  const [rows, setRows] = useState<Row[]>([]);
  const [busy, setBusy] = useState(false);

  const build = useCallback(async () => {
    let notif = false; let loc = false; let notifAsk = true; let locAsk = true;
    try { const p = await Notifications.getPermissionsAsync(); notif = p.granted; notifAsk = (p as any).canAskAgain !== false; } catch {}
    try { const p = await Location.getForegroundPermissionsAsync(); loc = p.granted; locAsk = (p as any).canAskAgain !== false; } catch {}
    setRows([
      {
        id: 'notif', title: 'الإشعارات',
        sub: notifAsk ? 'للأذان والأذكار والتذكيرات' : 'مقفولة من إعدادات الموبايل — افتحها من هناك',
        ok: notif, act: !notif && !notifAsk ? () => openNotificationSettings() : undefined,
      },
      {
        id: 'loc', title: 'الموقع',
        sub: locAsk ? 'لحساب المواقيت والقبلة بدقة' : 'مقفول من إعدادات الموبايل — افتحه من هناك',
        ok: loc, act: !loc && !locAsk ? () => openAppDetails() : undefined,
      },
      { id: 'alarm', title: 'المنبّهات الدقيقة', sub: 'عشان الأذان يوصل في ثانيته', ok: canScheduleExact(), act: () => openExactAlarmSettings() },
      { id: 'dnd', title: 'عدم الإزعاج', sub: 'عشان إشعار الأذان يعدّي الصامت — بنطلب الإذن بس، ومش بنغيّر إعدادات الموبايل', ok: hasDndAccess(), act: () => openDndSettings() },
      { id: 'battery', title: 'تشغيل في الخلفية', sub: 'استثناء من توفير البطارية — على هواوي القايمة دي اسمها «مدير التشغيل»', ok: isIgnoringBattery(), warn: true, optional: true, act: () => openBatterySettings() },
      {
        id: 'auto', title: 'التشغيل التلقائي',
        sub: 'اختياري: بيفرق في شاومي وأوبو وفيفو وهواوي — التطبيق مش بيعرف يقرأه، فبنسيبك تتأكد بنفسك',
        ok: false, optional: true, act: () => showAutostartGuide(),
      },
    ]);
  }, []);

  const timer = useRef<any>(null);
  const shown = useRef(false);

  const manual = useRef(false);
  const hide = useCallback(() => {
    setShow(false);
    shown.current = false;
    manual.current = false;
    if (timer.current) { clearInterval(timer.current); timer.current = null; }
  }, []);

  const check = useCallback(async () => {
    try {
      if (forced) { forced = false; manual.current = true; shown.current = true; setShow(true); await build(); return; }
      // opened from Settings: stay open until the user closes it, whatever was recorded before
      if (manual.current) { setShow(true); await build(); return; }
      const done = await AsyncStorage.getItem(KEY);
      if (done) { hide(); return; }
      if (!shown.current) { shown.current = true; setShow(true); }
      await build();
    } catch {}
  }, [build, hide]);

  useEffect(() => {
    check();
    const sub = AppState.addEventListener('change', (v) => { if (v === 'active') check(); });
    const f = () => { check(); };
    subs.add(f);
    timer.current = setInterval(() => { if (shown.current) build(); }, 2500);
    return () => { sub.remove(); subs.delete(f); if (timer.current) { clearInterval(timer.current); timer.current = null; } };
  }, [check, build]);

  if (!show) return null;

  const finish = async () => {
    try { await AsyncStorage.setItem(KEY, '1'); } catch {}
    hide();
    tryAutoRestore(true);
  };

  // One button: the in-app dialogs only, then it closes and records the answer.
  const askAll = async () => {
    if (busy) return;
    setBusy(true);
    let notif = false; let loc = false;
    try {
      const p = await Notifications.getPermissionsAsync();
      if (p.granted) notif = true;
      else if ((p as any).canAskAgain !== false) notif = !!(await Notifications.requestPermissionsAsync()).granted;
    } catch {}
    if (notif) { try { await AsyncStorage.setItem('perm-asked-notif', '1'); } catch {} }
    try {
      const p = await Location.getForegroundPermissionsAsync();
      if (p.granted) loc = true;
      else if ((p as any).canAskAgain !== false) loc = !!(await Location.requestForegroundPermissionsAsync()).granted;
    } catch {}
    setBusy(false);
    await build();
    if (notif && loc) await finish();
  };

  return (
    <Modal visible transparent={false} animationType="fade" onRequestClose={finish}>
      <View style={s.root}>
        <ScrollView contentContainerStyle={s.scroll}>
          <View style={s.badge}><Icon name="bell" size={32} color={colors.gold} /></View>
          <Text style={s.title}>جهّز بصيرة مرة واحدة</Text>
          <Text style={s.body}>دوسة واحدة، وهيظهرلك سؤال من التطبيق نفسه. اللي بيتفتح من إعدادات الموبايل جنبه زرار «افتح».</Text>
          {rows.map((r) => (
            <View key={r.id} style={s.row}>
              <View style={[s.dot, r.ok ? s.dotOk : r.optional ? s.dotOpt : r.warn ? s.dotWarn : null]}>
                {r.ok ? <Icon name="check" size={14} color={colors.bgTop} /> : null}
              </View>
              <View style={{ flex: 1, alignItems: 'flex-end', paddingRight: 4 }}>
                <Text style={s.rt}>{r.title}</Text>
                <Text style={s.rs}>{!r.ok && !r.optional && !r.warn ? r.sub + ' — لو رفضتها التطبيق بيفضل شغال' : r.sub}</Text>
              </View>
              {r.act && !r.ok ? (
                <TouchableOpacity activeOpacity={0.8} onPress={r.act} style={s.optBtn}>
                  <Text style={s.optTxt}>افتح</Text>
                </TouchableOpacity>
              ) : null}
            </View>
          ))}
          <TouchableOpacity style={[s.done, busy && { opacity: 0.6 }]} activeOpacity={0.85} onPress={askAll}>
            <Text style={s.doneTxt}>{busy ? 'ثانية…' : 'سماح للكل'}</Text>
          </TouchableOpacity>
          <TouchableOpacity style={s.skip} activeOpacity={0.8} onPress={finish}>
            <Text style={s.skipTxt}>بعدين</Text>
          </TouchableOpacity>
          <Text style={s.note}>الأذان بيشتغل حتى لو رفضت أي إذن، بس ممكن يتأخر دقايق على بعض الأجهزة. تقدر ترجع للشاشة دي من الإعدادات ← الصلاحيات.</Text>
        </ScrollView>
      </View>
    </Modal>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  root: { flex: 1, backgroundColor: colors.bgTop },
  scroll: { padding: 24, paddingTop: 70, alignItems: 'stretch' },
  badge: { alignSelf: 'center', width: 76, height: 76, borderRadius: 38, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, marginBottom: 18 },
  title: { color: colors.text, fontSize: 22, fontWeight: '700', textAlign: 'center', marginBottom: 10 },
  body: { color: colors.muted, fontSize: 14, lineHeight: 23, textAlign: 'center', marginBottom: 18, writingDirection: 'rtl' },
  row: { flexDirection: 'row-reverse', alignItems: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, borderRadius: 18, padding: 14, marginBottom: 10, gap: 10 },
  rt: { color: colors.text, fontSize: 15.5, fontWeight: '600' },
  rs: { color: colors.muted, fontSize: 12, marginTop: 3, textAlign: 'right' },
  dot: { width: 26, height: 26, borderRadius: 13, borderWidth: 1, borderColor: colors.gold, alignItems: 'center', justifyContent: 'center' },
  dotOk: { backgroundColor: colors.primary, borderColor: colors.primary },
  dotOpt: { borderColor: colors.glassBorder },
  dotWarn: { borderColor: colors.gold, backgroundColor: colors.gold + '22' },
  optBtn: { alignItems: 'center', paddingVertical: 10 },
  optTxt: { color: colors.muted, fontSize: 13, textDecorationLine: 'underline' },
  done: { marginTop: 8, backgroundColor: colors.gold, paddingVertical: 15, borderRadius: 18, alignItems: 'center' },
  doneTxt: { color: colors.bgTop, fontSize: 16, fontWeight: '700' },
  skip: { alignItems: 'center', paddingVertical: 12 },
  skipTxt: { color: colors.muted, fontSize: 14 },
  note: { color: colors.muted, fontSize: 11.5, textAlign: 'center', marginTop: 6, lineHeight: 18 },
}));
