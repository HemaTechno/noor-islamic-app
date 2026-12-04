import React, { useCallback, useEffect, useRef, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet, AppState, Modal, ScrollView, PermissionsAndroid, Platform } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import * as Notifications from 'expo-notifications';
import * as Location from 'expo-location';
import { Icon } from './Icon';
import { colors, lazyStyles } from '../theme';
import {
  canScheduleExact, openExactAlarmSettings, isIgnoringBattery, openBatterySettings,
  hasOverlayPermission, openOverlaySettings, hasStorageAccess, openStorageSettings,
} from '../native';
import { tryAutoRestore } from '../backup';

import { showAutostartGuide } from '../autostartGuide';
const KEY = 'perms-v1';
const DND_KEY = 'onboard-dnd-v1';

type Row = { id: string; title: string; sub: string; ok: boolean | null; act: () => void; manual?: boolean };
const MANUAL_KEY = 'perms-manual-v1';

/** First run: asks for everything the adhan and reminders need in one place, so nothing has to be hunted in settings. */
export function PermissionsGate() {
  const [show, setShow] = useState(false);
  const [rows, setRows] = useState<Row[]>([]);

  const build = useCallback(async () => {
    let notif = false; let loc = false;
    try { notif = (await Notifications.getPermissionsAsync()).granted; } catch {}
    try { loc = (await Location.getForegroundPermissionsAsync()).granted; } catch {}
    const refresh = () => build();
    let manualDone = false;
    try { manualDone = (await AsyncStorage.getItem(MANUAL_KEY + '-auto')) === '1'; } catch {}
    setRows([
      { id: 'notif', title: 'الإشعارات', sub: 'للأذان والأذكار والتذكيرات', ok: notif, act: async () => { try { await Notifications.requestPermissionsAsync(); } catch {} refresh(); } },
      { id: 'loc', title: 'الموقع', sub: 'لحساب مواقيت الصلاة والقبلة بدقة', ok: loc, act: async () => { try { await Location.requestForegroundPermissionsAsync(); } catch {} refresh(); } },
      { id: 'alarm', title: 'المنبّهات الدقيقة', sub: 'عشان الأذان يوصل في ثانيته', ok: canScheduleExact(), act: () => openExactAlarmSettings() },
      { id: 'battery', title: 'تشغيل في الخلفية', sub: 'استثناء من توفير البطارية', ok: isIgnoringBattery(), act: () => openBatterySettings() },
      { id: 'auto', title: 'التشغيل التلقائي', sub: 'يدوي: الجهاز مابيقولناش لو فعّلتها. افتح الصفحة وفعّل التشغيل التلقائي والثانوي والخلفية، وبعدين اضغط «عملتها».', ok: manualDone, manual: true, act: () => showAutostartGuide() },
      { id: 'files', title: 'الوصول للملفات', sub: 'لحفظ نسخة احتياطية في Documents/Baseera ونلاقيها لوحدنا لو نزّلت التطبيق تاني', ok: hasStorageAccess(), act: async () => { if (Number(Platform.Version) >= 30) openStorageSettings(); else { try { await PermissionsAndroid.requestMultiple([PermissionsAndroid.PERMISSIONS.READ_EXTERNAL_STORAGE, PermissionsAndroid.PERMISSIONS.WRITE_EXTERNAL_STORAGE]); } catch {} refresh(); } } },
      { id: 'overlay', title: 'العرض فوق التطبيقات', sub: 'لشاشة سؤال «هل صلّيتها؟» عند دخول الوقت', ok: hasOverlayPermission(), act: () => openOverlaySettings() },
    ]);
  }, []);

  const timer = useRef<any>(null);
  const shown = useRef(false);
  const check = useCallback(async () => {
    try {
      const done = await AsyncStorage.getItem(KEY);
      const dnd = await AsyncStorage.getItem(DND_KEY);
      if (done || !dnd) {
        setShow(false);
        shown.current = false;
        // once the gate is settled there is nothing left to watch: stop the 2.5 s poll instead of running it forever
        if (timer.current) { clearInterval(timer.current); timer.current = null; }
        return;
      }
      // rebuild only on the transition to visible, not on every poll
      if (!shown.current) { shown.current = true; setShow(true); build(); }
    } catch {}
  }, [build]);

  useEffect(() => {
    check();
    const sub = AppState.addEventListener('change', (v) => { if (v === 'active') check(); });
    timer.current = setInterval(check, 2500);
    return () => { sub.remove(); if (timer.current) { clearInterval(timer.current); timer.current = null; } };
  }, [check]);

  if (!show) return null;
  const finish = async () => { await AsyncStorage.setItem(KEY, '1'); setShow(false); tryAutoRestore(true); };

  return (
    <Modal visible transparent={false} animationType="fade" onRequestClose={() => {}}>
      <View style={s.root}>
        <ScrollView contentContainerStyle={s.scroll}>
          <View style={s.badge}><Icon name="bell" size={32} color={colors.gold} /></View>
          <Text style={s.title}>جهّز بصيرة مرة واحدة</Text>
          <Text style={s.body}>فعّل الأذونات دي عشان الأذان والأذكار يشتغلوا في وقتهم من غير ما تدوّر في الإعدادات.</Text>
          {rows.map((r) => (
            <View key={r.id} style={s.row}>
              <View style={{ gap: 6, alignItems: 'center' }}>
                <TouchableOpacity activeOpacity={0.8} onPress={r.act} style={[s.btn, !r.manual && r.ok && s.btnOk]}>
                  {!r.manual && r.ok ? <Icon name="check" size={16} color={colors.bgTop} /> : <Text style={s.btnTxt}>{r.manual ? 'افتح' : 'تفعيل'}</Text>}
                </TouchableOpacity>
                {r.manual && (
                  <TouchableOpacity activeOpacity={0.8} onPress={async () => { try { await AsyncStorage.setItem(MANUAL_KEY + '-' + r.id, r.ok ? '0' : '1'); } catch {} build(); }} style={[s.btn, r.ok && s.btnOk]}>
                    {r.ok ? <Icon name="check" size={16} color={colors.bgTop} /> : <Text style={s.btnTxt}>عملتها</Text>}
                  </TouchableOpacity>
                )}
              </View>
              <View style={{ flex: 1, alignItems: 'flex-end', paddingRight: 4 }}>
                <Text style={s.rt}>{r.title}</Text>
                <Text style={s.rs}>{r.sub}</Text>
              </View>
            </View>
          ))}
          <TouchableOpacity style={s.done} activeOpacity={0.85} onPress={finish}>
            <Text style={s.doneTxt}>تمام، كمّل</Text>
          </TouchableOpacity>
          <Text style={s.note}>تقدر ترجع لها أي وقت من الإعدادات.</Text>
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
  btn: { minWidth: 64, height: 36, borderRadius: 12, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.gold, paddingHorizontal: 12 },
  btnOk: { backgroundColor: colors.primary, borderColor: colors.primary },
  btnTxt: { color: colors.gold, fontSize: 13.5, fontWeight: '600' },
  done: { marginTop: 14, backgroundColor: colors.gold, paddingVertical: 15, borderRadius: 18, alignItems: 'center' },
  doneTxt: { color: colors.bgTop, fontSize: 16, fontWeight: '700' },
  note: { color: colors.muted, fontSize: 11.5, textAlign: 'center', marginTop: 14 },
}));
