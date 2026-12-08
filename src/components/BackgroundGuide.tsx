import React, { useCallback, useEffect, useRef, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet, AppState, Modal, ScrollView } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Icon } from './Icon';
import { useOverlaySlot } from './overlay';
import { colors, lazyStyles } from '../theme';
import { canScheduleExact, hasDndAccess, isIgnoringBattery, openBatterySettings, openExactAlarmSettings, openNotificationSettings, openAppDetails, openAutostartSettings, openDndSettings } from '../native';

const DONE_KEY = 'bgguide-v1';
const subs = new Set<() => void>();
/** Opens the guide again from settings. */
export function openBackgroundGuide() { subs.forEach((f) => f()); }

type Step = { id: string; title: string; sub: string; btn?: string; act?: () => void; ok: boolean | null };

/** Walks the user through the phone switches that decide whether the adhan can fire when the app is closed (EMUI, MIUI, ColorOS...). */
export function BackgroundGuide() {
  const [show, setShow] = useState(false);
  const [, tick] = useState(0);
  const [marked, setMarked] = useState<Record<string, boolean>>({});
  useEffect(() => { AsyncStorage.multiGet(['bg-m-auto', 'bg-m-notif', 'bg-m-lock']).then((r) => { const m: Record<string, boolean> = {}; r.forEach(([k, v]) => { if (v === '1') m[k.replace('bg-m-', '')] = true; }); setMarked(m); }).catch(() => {}); }, []);

  const check = useCallback(async () => {
    try {
      const done = await AsyncStorage.getItem(DONE_KEY);
      const perms = await AsyncStorage.getItem('perms-v1');
      if (!done && perms) setShow(true);
    } catch {}
  }, []);

  const open = useRef(false);
  open.current = show;
  useEffect(() => {
    const f = () => setShow(true);
    subs.add(f);
    check();
    const sub = AppState.addEventListener('change', (v) => { if (v === 'active') { tick((x) => x + 1); check(); } });
    // this tick only refreshes the permission rows while the sheet is on screen; when it is closed it was
    // re-rendering this component every 2 s for nothing
    const t = setInterval(() => { if (open.current) tick((x) => x + 1); }, 2000);
    const t2 = setInterval(check, 4000);
    return () => { subs.delete(f); sub.remove(); clearInterval(t); clearInterval(t2); };
  }, [check]);

  const slot = useOverlaySlot('guide', show);
  if (!show || !slot) return null;
  const mark = (id: string) => { const on = !marked[id]; setMarked((m) => ({ ...m, [id]: on })); AsyncStorage.setItem('bg-m-' + id, on ? '1' : '0').catch(() => {}); };
  const steps: Step[] = [
    { id: 'battery', title: '١. السماح بالتشغيل في الخلفية', sub: 'هتظهر رسالة: اختار «سماح». ده بيمنع النظام إنه يوقف بصيرة وقت الأذان.', btn: 'افتح', act: () => openBatterySettings(), ok: isIgnoringBattery() },
    { id: 'auto', title: '٢. التشغيل التلقائي (هواوي وغيرها) · يدوي', sub: 'الجهاز مابيقولناش لو فعّلتها، فاضغط «عملتها» بعد ما تخلص. هتفتح صفحة التطبيقات. دوّر على بصيرة، وقف «إدارة تلقائية»، وفعّل: تشغيل تلقائي، تشغيل ثانوي، تشغيل في الخلفية.', btn: 'افتح', act: () => { if (!openAutostartSettings()) openAppDetails(); }, ok: marked.auto || null },
    { id: 'dnd', title: '٣. وضع عدم الإزعاج', sub: 'فعّل بصيرة في قائمة «الوصول لوضع عدم الإزعاج». من غيرها الأذان بيتكتم لو الموبايل صامت أو في عدم الإزعاج.', btn: 'افتح', act: () => openDndSettings(), ok: hasDndAccess() },
    { id: 'notif', title: '٤. الإشعارات والصوت · يدوي', sub: 'تأكد إن الإشعارات شغالة، والبانر شغال، والصوت شغال لكل القنوات.', btn: 'افتح', act: () => openNotificationSettings(), ok: marked.notif || null },
    { id: 'alarm', title: '٥. المنبّهات الدقيقة', sub: 'عشان الأذان يوصل في ثانيته. لو الصفحة مش بتفتح يبقى مفعّلة تلقائياً.', btn: 'افتح', act: () => openExactAlarmSettings(), ok: canScheduleExact() },
    { id: 'lock', title: '٦. تثبيت التطبيق في الأخيرة · يدوي', sub: 'افتح شاشة التطبيقات الأخيرة، واسحب بطاقة بصيرة لتحت أو اضغط على القفل عشان ما يتقفلش.', ok: marked.lock || null },
  ];
  const finish = async () => { await AsyncStorage.setItem(DONE_KEY, '1'); setShow(false); };
  const later = () => setShow(false);

  return (
    <Modal visible transparent={false} animationType="fade" onRequestClose={later}>
      <View style={s.root}>
        <ScrollView contentContainerStyle={s.scroll}>
          <View style={s.badge}><Icon name="bell" size={32} color={colors.gold} /></View>
          <Text style={s.title}>شغّل الأذان في الخلفية</Text>
          <Text style={s.body}>بعض الأجهزة بتقفل التطبيقات لوحدها. خطوات سريعة مرة واحدة عشان الأذان يشتغل والتطبيق مقفول.</Text>
          {steps.map((st) => (
            <View key={st.id} style={s.row}>
              <View style={{ flex: 1, alignItems: 'flex-end' }}>
                <Text style={s.rt}>{st.title}</Text>
                <Text style={s.rs}>{st.sub}</Text>
                <View style={{ flexDirection: 'row-reverse', gap: 8, marginTop: 10 }}>
                  {!!st.act && <TouchableOpacity activeOpacity={0.8} onPress={() => { st.act!(); }} style={s.btn}><Text style={s.btnTxt}>{st.btn}</Text></TouchableOpacity>}
                  {['auto', 'notif', 'lock'].includes(st.id)
                    ? (st.ok === true
                      ? <TouchableOpacity activeOpacity={0.8} onPress={() => mark(st.id)} style={s.okPill}><Icon name="check" size={14} color={colors.bgTop} /><Text style={s.okTxt}>عملتها</Text></TouchableOpacity>
                      : <TouchableOpacity activeOpacity={0.8} onPress={() => mark(st.id)} style={s.btnGhost}><Text style={s.ghostTxt}>عملتها</Text></TouchableOpacity>)
                    : (st.ok === true && <View style={s.okPill}><Icon name="check" size={14} color={colors.bgTop} /><Text style={s.okTxt}>تمام</Text></View>)}
                </View>
              </View>
            </View>
          ))}
          <TouchableOpacity style={s.done} activeOpacity={0.85} onPress={finish}><Text style={s.doneTxt}>خلصت</Text></TouchableOpacity>
          <TouchableOpacity onPress={later} style={{ alignSelf: 'center', padding: 12 }}><Text style={s.note}>لاحقاً (تقدر ترجع لها من الإعدادات)</Text></TouchableOpacity>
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
  row: { backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, borderRadius: 18, padding: 14, marginBottom: 10 },
  rt: { color: colors.text, fontSize: 15.5, fontWeight: '600', textAlign: 'right' },
  rs: { color: colors.muted, fontSize: 12.5, marginTop: 4, textAlign: 'right', lineHeight: 20, writingDirection: 'rtl' },
  btn: { minWidth: 70, height: 34, borderRadius: 12, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.gold, paddingHorizontal: 14 },
  btnTxt: { color: colors.gold, fontSize: 13.5, fontWeight: '600' },
  btnGhost: { minWidth: 56, height: 34, borderRadius: 12, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder, paddingHorizontal: 12 },
  ghostTxt: { color: colors.text, fontSize: 13.5 },
  okPill: { flexDirection: 'row-reverse', alignItems: 'center', gap: 4, height: 34, borderRadius: 12, backgroundColor: colors.primary, paddingHorizontal: 12 },
  okTxt: { color: colors.bgTop, fontSize: 13, fontWeight: '700' },
  done: { marginTop: 14, backgroundColor: colors.gold, paddingVertical: 15, borderRadius: 18, alignItems: 'center' },
  doneTxt: { color: colors.bgTop, fontSize: 16, fontWeight: '700' },
  note: { color: colors.muted, fontSize: 12, textAlign: 'center' },
}));
