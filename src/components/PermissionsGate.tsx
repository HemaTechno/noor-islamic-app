import React, { useCallback, useEffect, useRef, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet, AppState, Modal, ScrollView } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Notifications from 'expo-notifications';
import * as Location from 'expo-location';
import { Icon } from './Icon';
import { colors, lazyStyles } from '../theme';
import { canScheduleExact, hasDndAccess, isIgnoringBattery, openBatterySettings, openDndSettings } from '../native';
import { tryAutoRestore } from '../backup';

import { showAutostartGuide } from '../autostartGuide';
const KEY = 'perms-v1';
const DND_DONE = 'perms-dnd-v1';
const DND_KEY = 'onboard-dnd-v1';
const MANUAL_KEY = 'perms-manual-v1';

type Row = { id: string; title: string; sub: string; ok: boolean | null; optional?: boolean; act?: () => void };

/**
 * First run: every permission the adhan needs is asked here, once, from inside the app.
 * Nothing here sends the user to the settings app; the one optional item (autostart) is
 * offered as a single button and the app works without it.
 */
export function PermissionsGate() {
  const [show, setShow] = useState(false);
  const [rows, setRows] = useState<Row[]>([]);
  const [busy, setBusy] = useState(false);

  const build = useCallback(async () => {
    let notif = false; let loc = false; let auto = false;
    try { notif = (await Notifications.getPermissionsAsync()).granted; } catch {}
    try { loc = (await Location.getForegroundPermissionsAsync()).granted; } catch {}
    try { auto = (await AsyncStorage.getItem(MANUAL_KEY + '-auto')) === '1'; } catch {}
    setRows([
      { id: 'notif', title: 'الإشعارات', sub: 'للأذان والأذكار والتذكيرات', ok: notif },
      { id: 'loc', title: 'الموقع', sub: 'لحساب المواقيت والقبلة بدقة', ok: loc },
      { id: 'alarm', title: 'المنبّهات الدقيقة', sub: 'مفعّلة مع التطبيق — عشان الأذان يوصل في ثانيته', ok: canScheduleExact() },
      { id: 'battery', title: 'تشغيل في الخلفية', sub: 'استثناء من توفير البطارية', ok: isIgnoringBattery() },
      { id: 'dnd', title: 'عدم الإزعاج', sub: 'عشان إشعار الأذان يعدّي عدم الإزعاج — بنطلب الإذن بس، ومش بنغيّر إعدادات الموبايل', ok: hasDndAccess(), act: () => openDndSettings() },
      { id: 'auto', title: 'التشغيل التلقائي', sub: 'اختياري: بيفرق في بعض الأجهزة (شاومي وأوبو وفيفو)', ok: auto, optional: true },
    ]);
  }, []);

  const timer = useRef<any>(null);
  const shown = useRef(false);
  const check = useCallback(async () => {
    try {
      const done = await AsyncStorage.getItem(KEY);
      const dnd = await AsyncStorage.getItem(DND_KEY);
      const dndDone = await AsyncStorage.getItem(DND_DONE);
      // the Do Not Disturb row is new: show the screen one more time so it gets asked
      if ((done && dndDone) || !dnd) {
        setShow(false);
        shown.current = false;
        if (timer.current) { clearInterval(timer.current); timer.current = null; }
        return;
      }
      if (!shown.current) { shown.current = true; setShow(true); build(); } else build();
    } catch {}
  }, [build]);

  useEffect(() => {
    check();
    const sub = AppState.addEventListener('change', (v) => { if (v === 'active') check(); });
    timer.current = setInterval(check, 2500);
    return () => { sub.remove(); if (timer.current) { clearInterval(timer.current); timer.current = null; } };
  }, [check]);

  if (!show) return null;
  const finish = async () => { await AsyncStorage.setItem(KEY, '1'); await AsyncStorage.setItem(DND_DONE, '1'); setShow(false); tryAutoRestore(true); };

  // One button, the in-app dialogs, in the order Android wants them.
  const askAll = async () => {
    if (busy) return;
    setBusy(true);
    try { await Notifications.requestPermissionsAsync(); } catch {}
    try { await AsyncStorage.setItem('perm-asked-notif', '1'); } catch {}
    try { await Location.requestForegroundPermissionsAsync(); } catch {}
    try { if (!isIgnoringBattery()) openBatterySettings(); } catch {}
    setBusy(false);
    build();
  };

  return (
    <Modal visible transparent={false} animationType="fade" onRequestClose={() => {}}>
      <View style={s.root}>
        <ScrollView contentContainerStyle={s.scroll}>
          <View style={s.badge}><Icon name="bell" size={32} color={colors.gold} /></View>
          <Text style={s.title}>جهّز بصيرة مرة واحدة</Text>
          <Text style={s.body}>دوسة واحدة، وهيظهرلك سؤال من التطبيق نفسه على كل إذن. بعد كده مش هنسألك تاني.</Text>
          {rows.map((r) => (
            <View key={r.id} style={s.row}>
              <View style={[s.dot, r.ok ? s.dotOk : r.optional ? s.dotOpt : null]}>
                {r.ok ? <Icon name="check" size={14} color={colors.bgTop} /> : null}
              </View>
              <View style={{ flex: 1, alignItems: 'flex-end', paddingRight: 4 }}>
                <Text style={s.rt}>{r.title}</Text>
                <Text style={s.rs}>{r.ok ? r.sub : r.optional ? r.sub : r.sub + ' — لو رفضتها التطبيق بيفضل شغال'}</Text>
              </View>
              {r.act && !r.ok ? (
                <TouchableOpacity activeOpacity={0.8} onPress={r.act} style={s.optBtn}>
                  <Text style={s.optTxt}>افتح</Text>
                </TouchableOpacity>
              ) : null}
            </View>
          ))}
          {!rows.find((r) => r.id === 'auto')?.ok && (
            <TouchableOpacity activeOpacity={0.8} onPress={() => showAutostartGuide()} style={s.optBtn}>
              <Text style={s.optTxt}>تشغيل تلقائي (اختياري)</Text>
            </TouchableOpacity>
          )}
          <TouchableOpacity style={[s.done, busy && { opacity: 0.6 }]} activeOpacity={0.85} onPress={askAll}>
            <Text style={s.doneTxt}>{busy ? 'ثانية…' : 'سماح للكل'}</Text>
          </TouchableOpacity>
          <TouchableOpacity style={s.skip} activeOpacity={0.8} onPress={finish}>
            <Text style={s.skipTxt}>بعدين</Text>
          </TouchableOpacity>
          <Text style={s.note}>وضع عدم الإزعاج هو الحاجة الوحيدة اللي بتفتح من الإعدادات، عشان الأذان يرن حتى لو الموبايل صامت. الأذان بيشتغل حتى لو رفضت أي إذن، بس ممكن يتأخر دقايق على بعض الأجهزة.</Text>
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
  optBtn: { alignItems: 'center', paddingVertical: 10 },
  optTxt: { color: colors.muted, fontSize: 13, textDecorationLine: 'underline' },
  done: { marginTop: 8, backgroundColor: colors.gold, paddingVertical: 15, borderRadius: 18, alignItems: 'center' },
  doneTxt: { color: colors.bgTop, fontSize: 16, fontWeight: '700' },
  skip: { alignItems: 'center', paddingVertical: 12 },
  skipTxt: { color: colors.muted, fontSize: 14 },
  note: { color: colors.muted, fontSize: 11.5, textAlign: 'center', marginTop: 6, lineHeight: 18 },
}));
