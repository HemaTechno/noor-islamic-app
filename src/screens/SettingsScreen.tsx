import React, { useEffect, useState } from 'react';
import { View, Text, TextInput, ScrollView, StyleSheet, TouchableOpacity, Image, AppState, Linking, PermissionsAndroid, Platform, Modal, Share } from 'react-native';
import { useAudioPlayer } from 'expo-audio';
import * as DocumentPicker from 'expo-document-picker';
import { showDialog } from '../components/Dialog';
import { ColorPicker, Slider } from '../components/ColorPicker';
import { Icon, IconName } from '../components/Icon';
import { Screen } from '../components/Glass';
import { PhotoCrop } from '../components/PhotoCrop';
import { Card, Chip, Segmented, Section, Sidebar, useRail, Stepper, Swatch, Title, ToggleRow } from '../components/ui';
import { useSettings } from '../useSettings';
import { PRAYER_KEYS, PrayerKey } from '../settings';
import { THEMES, colors, lazyStyles } from '../theme';

const ICONS = [
  { id: 'IconDefault', name: 'بصيرة', sub: 'أخضر غامق وكريمي', thumb: require('../../assets/icons/thumb_a.png') },
  { id: 'IconNavy', name: 'كحلي', sub: 'كحلي ونعناعي', thumb: require('../../assets/icons/thumb_b.png') },
  { id: 'IconBlack', name: 'أسود', sub: 'أسود وذهبي', thumb: require('../../assets/icons/thumb_c.png') },
  { id: 'IconCream', name: 'كريمي', sub: 'كريمي وأخضر', thumb: require('../../assets/icons/thumb_d.png') },
];
import { METHODS, PRAYER_NAMES } from '../prayer';
import { SOUNDS, reschedule, DEFAULT_ADHAN } from '../notifications';
import * as FileSystem from 'expo-file-system/legacy';
import * as Application from 'expo-application';
import { PREVIEW } from '../sounds';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { saveNow, setBackupPass, tryAutoRestore } from '../backup';
import { encryptionReport, migrateLocalData, EncReport, readBootLog, storageDegraded } from '../secureStorage';
import { restartApp } from '../native';
import { showAutostartGuide } from '../autostartGuide';
import { AppStats, cachedStats, fetchStats } from '../installPing';
import { openBackgroundGuide } from '../components/BackgroundGuide';
import { openPermissionsScreen, permissionStatus, PermStatus } from '../components/PermissionsGate';
import { HOME_SHAPES } from './home/Shapes';
import { isIgnoringBattery, openBatterySettings, canScheduleExact, openExactAlarmSettings, nativeImportSound, hasOverlayPermission, openOverlaySettings, hasDndAccess, openDndSettings, testLock, hasStorageAccess, openStorageSettings, pinWidget, alarmVolume, openSoundSettings, widgetLog, clearWidgetLog, getAppIcon, setAppIcon } from '../native';
import type { WidgetLogData } from '../native';

const BG = ['#10152E', '#0F1D3A', '#0B2B3A', '#1A1245', '#2A1250', '#3A1022', '#1B1405', '#000000', '#FFFFFF', '#0E4D3A', '#1F2937'];
const TXT = ['#FFFFFF', '#F7F5EC', '#FFD479', '#4FE3BF', '#14231F', '#FFB3C7'];
const ACC = ['#4FE3BF', '#8B7BFF', '#FFD479', '#FF7A9C', '#5AB0FF', '#B8F36B'];
const RADII = [{ v: 0, l: 'مربّع' }, { v: 16, l: 'خفيف' }, { v: 28, l: 'متوسط' }, { v: 44, l: 'دائري' }];
const PRAYER_ROWS: { k: 'fajr' | 'dhuhr' | 'asr' | 'maghrib' | 'isha'; l: string }[] = [
  { k: 'fajr', l: 'الفجر' }, { k: 'dhuhr', l: 'الظهر' }, { k: 'asr', l: 'العصر' }, { k: 'maghrib', l: 'المغرب' }, { k: 'isha', l: 'العشاء' },
];
const WIDGETS: { id: string; name: string; desc: string }[] = [
  { id: 'PrayerWidgetProvider', name: 'الصلاة', desc: 'الصلاة القادمة والعدّاد وحالة الإقامة' },
  { id: 'QuranWidgetProvider', name: 'القرآن', desc: 'مشغّل التلاوة: السورة والقارئ والتقدّم والتشغيل' },
  { id: 'AllWidgetProvider', name: 'الشاملة', desc: 'الوقت والمواقيت والورد في كارت واحد' },
];

type Tab = 'look' | 'widget' | 'alerts' | 'times' | 'more';
const TABS: { id: Tab; label: string; icon: IconName }[] = [
  { id: 'look', label: 'المظهر', icon: 'palette' },
  { id: 'widget', label: 'الويدجت', icon: 'grid' },
  { id: 'alerts', label: 'الأذان', icon: 'volume' },
  { id: 'times', label: 'المواقيت', icon: 'clock' },
  { id: 'more', label: 'معلومات', icon: 'info' },
];

/** The adhan plays on the alarm stream: if that stream is at zero the app says so instead of changing the volume. */
function AlarmVolumeNote() {
  const [v, setV] = useState(-1);
  useEffect(() => { setV(alarmVolume()); }, []);
  if (v < 0 || v > 0.001) return null;
  return (
    <View style={{ marginTop: 10 }}>
      <Text style={{ color: '#F5A623', fontSize: 12.5, textAlign: 'right' }}>صوت المنبّه على صفر، فالأذان مش هيتسمع. التطبيق مش بيغيّر صوت الموبايل بنفسه.</Text>
      <Chip label="افتح إعدادات الصوت" onPress={() => openSoundSettings()} style={{ alignSelf: 'flex-end', marginTop: 8 }} />
    </View>
  );
}

export default function SettingsScreen() {
  const rail = useRail();
  const [st, commit] = useSettings();
  const [tab, setTab] = useState<Tab>('look');
  const [stats, setStats] = useState<AppStats>({});
  useEffect(() => {
    if (tab !== 'more') return;
    cachedStats().then(setStats);
    fetchStats().then(setStats);
  }, [tab]);
  const fmt = (n?: number) => (typeof n === 'number' && n > 0 ? n.toLocaleString('en-US') : '—');
  const [wMore, setWMore] = useState(false);
  const [diag, setDiag] = useState<WidgetLogData | null>(null);
  const [diagOpen, setDiagOpen] = useState(false);
  const [appIcon, setAppIconState] = useState(getAppIcon());
  const [backupOn, setBackupOn] = useState(false);
  const [pass, setPass] = useState('');
  const [pass2, setPass2] = useState('');
  const [showPass, setShowPass] = useState(false);
  const [busyBk, setBusyBk] = useState(false);
  const [enc, setEnc] = useState<EncReport | null>(null);
  useEffect(() => { encryptionReport().then(setEnc).catch(() => {}); }, []);
  const retryEnc = async () => { await migrateLocalData(); setEnc(await encryptionReport()); };
  const openBootLog = async () => {
    const log = await readBootLog();
    showDialog({
      title: 'سجل التشغيل',
      icon: 'info',
      body: (storageDegraded() ? 'مفتاح الأمان مردّش في الجلسة دي، فالتشفير متوقف والتطبيق شغّال من غيره.\n\n' : '') + (log || 'مفيش سجل لسه.'),
    });
  };
  useEffect(() => { AsyncStorage.getItem('backup-on').then((v) => setBackupOn(v === '1')).catch(() => {}); }, []);
  const savePasskey = async () => {
    if (pass.trim().length < 8) { showDialog({ title: 'الباسكي قصير', body: 'خليه ٨ حروف أو أكتر.' }); return; }
    if (pass !== pass2) { showDialog({ title: 'الباسكيان مش زي بعض', body: 'اكتبه تاني بنفس الشكل.' }); return; }
    setBusyBk(true);
    setBackupPass(pass);
    await AsyncStorage.setItem('backup-on', '1').catch(() => {});
    setBackupOn(true);
    const ok = await saveNow();
    setBusyBk(false);
    showDialog({ title: ok ? 'اتحفظت نسختك' : 'ماتحفظتش', body: ok ? 'الملف في Documents/بصيرة/baseera-backup.json. الباسكي مش محفوظ في أي مكان، احفظه.' : 'اتأكد إن بصيرة مسموح لها بالوصول للملفات وجرّب تاني.' });
  };
  const doRestore = async () => {
    if (pass.length < 8) { showDialog({ title: 'اكتب الباسكي', body: 'نفس الباسكي اللي عملت بيه النسخة.' }); return; }
    setBusyBk(true);
    setBackupPass(pass);
    const ok = await tryAutoRestore(false);
    setBusyBk(false);
    if (ok) showDialog({ title: 'رجعت بياناتك', body: 'هنعيد تشغيل التطبيق دلوقتي.', buttons: [{ text: 'تمام', style: 'primary', onPress: () => restartApp() }] });
    else showDialog({ title: 'مش عارف أرجّع', body: 'يا الباسكي غلط يا مفيش نسخة على الجهاز. مفيش حاجة اتغيّرت.' });
  };
  const [perm, setPerm] = useState<PermStatus | null>(null);
  useEffect(() => {
    const read = () => { permissionStatus().then(setPerm).catch(() => {}); };
    read();
    const sub = AppState.addEventListener('change', (v) => { if (v === 'active') read(); });
    return () => sub.remove();
  }, []);
  const arNum = (n: number) => n.toLocaleString('ar-EG');
  const openDiag = () => { setDiag(widgetLog()); setDiagOpen(true); };
  const diagText = () => {
    const d: WidgetLogData = diag || { fails: [], oks: {} };
    const f = (t: number) => { try { return new Date(t).toLocaleString('en-GB'); } catch { return String(t); } };
    const okKeys = Object.keys(d.oks || {});
    const lines: string[] = [
      'بصيرة - تشخيص الويدجت',
      'الإصدار ' + (Application.nativeApplicationVersion || '—') + ' (' + (Application.nativeBuildVersion || '—') + ')',
      'الوقت ' + f(Date.now()),
      '',
      'آخر رسم ناجح لكل ويدجت:',
      ...okKeys.map((k) => '  ' + k + ' · ' + f(d.oks[k].t) + ' · ' + d.oks[k].w + 'x' + d.oks[k].h + 'dp'),
      '',
      'أخطاء (' + d.fails.length + '):',
      ...d.fails.map((e) => '  ' + f(e.t) + ' · ' + e.tag + (e.w ? ' · ' + e.w + 'x' + e.h + 'dp' : '') + '\n    ' + e.err),
    ];
    return lines.join('\n');
  };
  const [prev, setPrev] = useState<string | null>(null);
  const customList = st.customSounds || [];
  const srcFor = (id: string | null) => (id ? (PREVIEW[id] || (customList.find((c) => c.id === id) ? { uri: customList.find((c) => c.id === id)!.uri } : null)) : null);
  const player = useAudioPlayer(srcFor(prev));
  useEffect(() => { if (prev) { player.seekTo(0); player.play(); } }, [prev]);
  const [exact, setExact] = useState(true);
  const [overlayOk, setOverlayOk] = useState(true);
  const [dndOk, setDndOk] = useState(true);
  useEffect(() => {
    const check = () => { setOverlayOk(hasOverlayPermission()); setDndOk(hasDndAccess()); };
    check();
    setExact(canScheduleExact());
    const sub = AppState.addEventListener('change', (v) => { if (v === 'active') check(); });
    return () => sub.remove();
  }, []);

  const [wd, setWd] = useState(() => ({ ...st.widget }));
  const [dCity, setDCity] = useState<string>(st.cityLang || 'ar');
  const [dirty, setDirty] = useState(false);
  useEffect(() => { if (!dirty) { setWd({ ...st.widget }); setDCity(st.cityLang || 'ar'); } }, [st.widget, st.cityLang]);
  const editW = (fn: (x: typeof wd) => void) => { setWd((p) => { const n = { ...p }; fn(n); return n; }); setDirty(true); };
  const saveW = () => {
    commit((x) => { x.widget = { ...wd }; x.cityLang = dCity as any; });
    setDirty(false);
    showDialog({ title: 'تم الحفظ', body: 'الويدجت اتحدّث على الشاشة الرئيسية.', icon: 'check' as any });
  };
  const w = wd;
  const pickSound = (keys: PrayerKey[], id: string) => {
    commit((x) => { keys.forEach((k) => { x.sound[k] = id; }); });
    if (srcFor(id)) { setPrev(null); setTimeout(() => setPrev(id), 60); } else { try { player.pause(); } catch {} }
  };
  const addSound = async () => {
    try {
      const r = await DocumentPicker.getDocumentAsync({ type: 'audio/*', copyToCacheDirectory: true });
      if (r.canceled || !r.assets?.[0]) return;
      const a = r.assets[0];
      const label = (a.name || 'أذان').replace(/\.[^.]+$/, '').slice(0, 28);
      const uri = nativeImportSound(a.uri, label);
      if (!uri) { showDialog({ title: 'تعذّر إضافة الملف', body: 'جرّب ملف صوت تاني (mp3 أو m4a).', icon: 'info' }); return; }
      const id = 'custom_' + Date.now();
      commit((x) => { x.customSounds = [...(x.customSounds || []), { id, label, uri }]; });
    } catch { showDialog({ title: 'تعذّر إضافة الملف', icon: 'info' }); }
  };
  const [photoBusy, setPhotoBusy] = useState(false);
  const pickWidgetPhoto = async () => {
    if (photoBusy) return;
    setPhotoBusy(true);
    try {
      const r = await DocumentPicker.getDocumentAsync({ type: 'image/*', copyToCacheDirectory: true });
      if (r.canceled || !r.assets?.[0]) return;
      const src = r.assets[0].uri;
      const dir = FileSystem.documentDirectory || FileSystem.cacheDirectory || '';
      if (!dir) { showDialog({ title: 'تعذّر حفظ الصورة', body: 'مفيش مساحة تخزين متاحة للتطبيق.', icon: 'info' }); return; }
      // a new file name every time: the old file may still be held by the preview, and a reused name shows a stale picture
      const dest = dir + 'widget-bg-' + Date.now() + '.jpg';
      let saved = false;
      try { await FileSystem.copyAsync({ from: src, to: dest }); saved = true; } catch {}
      if (!saved) {
        try {
          const b64 = await FileSystem.readAsStringAsync(src, { encoding: FileSystem.EncodingType.Base64 });
          await FileSystem.writeAsStringAsync(dest, b64, { encoding: FileSystem.EncodingType.Base64 });
          saved = true;
        } catch {}
      }
      if (!saved) { showDialog({ title: 'تعذّر حفظ الصورة', body: 'جرّب صورة تانية من معرض الصور.', icon: 'info' }); return; }
      const old = w.photo;
      editW((x) => { x.photo = dest; x.photoZoom = 1; x.photoX = 0.5; x.photoY = 0.5; });
      if (old && old !== dest) setTimeout(() => { FileSystem.deleteAsync(old, { idempotent: true }).catch(() => {}); }, 1500);
      try { FileSystem.deleteAsync(src, { idempotent: true }).catch(() => {}); } catch {}
    } catch { showDialog({ title: 'تعذّر اختيار الصورة', body: 'جرّب صورة تانية من المعرض.', icon: 'info' }); }
    finally { setPhotoBusy(false); }
  };
  const clearWidgetPhoto = () => {
    const old = w.photo;
    editW((x) => { x.photo = null; });
    if (old) setTimeout(() => { FileSystem.deleteAsync(old, { idempotent: true }).catch(() => {}); }, 1500);
  };
  const removeSound = (id: string) => commit((x) => {
    x.customSounds = (x.customSounds || []).filter((c) => c.id !== id);
    PRAYER_KEYS.forEach((k) => { if (x.sound[k] === id) x.sound[k] = DEFAULT_ADHAN; });
  });
  const playing = !!prev;
  const togglePreview = (id: string) => {
    if (prev === id) { setPrev(null); try { player.pause(); } catch {} return; }
    if (srcFor(id)) { setPrev(null); setTimeout(() => setPrev(id), 60); }
  };
  const known = (id: string) => id === 'default' || id === 'none' || SOUNDS.some((o) => o.id === id) || customList.some((c) => c.id === id);
  const SoundChips = ({ keys, current }: { keys: PrayerKey[]; current: string }) => {
    const cur = known(current) ? current : DEFAULT_ADHAN;
    const rows = [...SOUNDS.filter((o) => o.file), ...customList.map((c) => ({ id: c.id, label: c.label, file: 'x' }))];
    const chips = SOUNDS.filter((o) => !o.file);
    return (
      <View>
        {rows.map((o) => {
          const on = cur === o.id; const pl = prev === o.id;
          return (
            <View key={o.id} style={[s.sndRow, on && { borderColor: colors.primary, backgroundColor: colors.primary + '1F' }]}>
              <TouchableOpacity onPress={() => pickSound(keys, o.id)} activeOpacity={0.85} style={[s.sndBtn, on ? { backgroundColor: colors.primary } : { borderWidth: 1, borderColor: colors.glassBorder }]}>
                <Icon name="check" size={14} color={on ? '#0B1512' : colors.muted} />
                <Text style={{ color: on ? '#0B1512' : colors.text, fontSize: 12.5, fontWeight: '700' }}>{on ? 'مختار' : 'اختيار'}</Text>
              </TouchableOpacity>
              <TouchableOpacity onPress={() => togglePreview(o.id)} activeOpacity={0.85} style={[s.sndPlay, pl && { backgroundColor: colors.gold + '33', borderColor: colors.gold }]}>
                <Icon name={pl ? 'close' : 'volume'} size={17} color={pl ? colors.gold : colors.text} />
              </TouchableOpacity>
              <Text style={s.sndName}>{o.label}</Text>
            </View>
          );
        })}
        <View style={[s.wrap, { marginTop: 8 }]}>
          {chips.map((o) => <Chip key={o.id} label={o.label} on={cur === o.id} onPress={() => pickSound(keys, o.id)} />)}
        </View>
      </View>
    );
  };

  return (
    <Screen>
      <Sidebar top={50} items={TABS as any} value={tab} onChange={(id) => setTab(id as any)} />
      <ScrollView style={{ marginTop: rail.top - 12 }} contentContainerStyle={[s.container, { paddingTop: 12 }]}>
        <Title icon="settings">الإعدادات</Title>
        {tab === 'look' && (<>
        <Section icon="palette">المظهر</Section>
        <Card>
          <View style={[s.wrap, { justifyContent: 'center' }]}>
            {THEMES.map((t) => (
              <TouchableOpacity key={t.id} onPress={() => commit((x) => { x.theme = t.id; })} style={[s.theme, { borderColor: st.theme === t.id ? colors.text : 'transparent' }]}>
                <View style={[s.themeThumb, { backgroundColor: t.bgMid, borderColor: t.glassBorder }]}>
                  <View style={{ height: 14, backgroundColor: t.bgTop }} />
                  <View style={{ position: 'absolute', top: 18, left: 8, right: 8, height: 9, borderRadius: 4, backgroundColor: t.card }} />
                  <View style={{ position: 'absolute', top: 31, left: 8, width: 26, height: 6, borderRadius: 3, backgroundColor: t.primary }} />
                  <View style={{ position: 'absolute', top: 31, right: 8, width: 12, height: 6, borderRadius: 3, backgroundColor: t.gold }} />
                  <View style={{ position: 'absolute', bottom: 0, left: 0, right: 0, height: 8, backgroundColor: t.tabBg }} />
                </View>
                <Text style={{ color: colors.text, fontSize: 12, marginTop: 4 }}>{t.name}</Text>
              </TouchableOpacity>
            ))}
          </View>
        </Card>

        <Section icon="grid">شكل الشاشة الرئيسية</Section>
        <Card>
          {HOME_SHAPES.map((sh) => {
            const on = (st.homeShape || 'ring') === sh.id;
            return (
              <TouchableOpacity key={sh.id} activeOpacity={0.85} onPress={() => commit((x) => { x.homeShape = sh.id; })}
                style={[s.shapeRow, on && { borderColor: colors.primary, backgroundColor: colors.primary + '1A' }]}>
                <View style={[s.shapeDot, on && { backgroundColor: colors.primary, borderColor: colors.primary }]}>
                  {on ? <Icon name="check" size={11} color="#0B1512" stroke={3} /> : null}
                </View>
                <View style={{ flex: 1, alignItems: 'flex-end' }}>
                  <Text style={s.shapeName}>{sh.name}</Text>
                  <Text style={s.shapeSub}>{sh.sub}</Text>
                </View>
              </TouchableOpacity>
            );
          })}
          <Text style={s.hint}>الشكل بيتغيّر على طول، واللون اللي فوق بيفضل زي ما هو. الاختيار بيتحفظ مع باقي إعداداتك، ويفضل بعد التحديث.</Text>
        </Card>

        <Section icon="grid">شكل الأيقونة</Section>
        <Card>
          {ICONS.map((ic) => {
            const on = appIcon === ic.id;
            return (
              <TouchableOpacity key={ic.id} activeOpacity={0.85}
                onPress={() => { if (setAppIcon(ic.id)) setAppIconState(ic.id); }}
                style={[s.shapeRow, on && { borderColor: colors.primary, backgroundColor: colors.primary + '1A' }]}>
                <View style={[s.shapeDot, on && { backgroundColor: colors.primary, borderColor: colors.primary }]}>
                  {on ? <Icon name="check" size={11} color="#0B1512" stroke={3} /> : null}
                </View>
                <Image source={ic.thumb} style={{ width: 48, height: 48, marginLeft: 10 }} />
                <View style={{ flex: 1, alignItems: 'flex-end' }}>
                  <Text style={s.shapeName}>{ic.name}</Text>
                  <Text style={s.shapeSub}>{ic.sub}</Text>
                </View>
              </TouchableOpacity>
            );
          })}
          <Text style={s.hint}>الأيقونة بتتغيّر على شاشة الموبايل خلال ثواني، وممكن تحتاج تسحب الشاشة الرئيسية أو تعيد تشغيلها عشان تظهر. الاختيار بيتحفظ، ويفضل بعد التحديث.</Text>
        </Card>

        </>)}

        {tab === 'widget' && (<>
        <Section icon="grid">الويدجت</Section>
        <Card>
          <View style={{ height: 128 }}>
            {w.photo
              ? <Image source={{ uri: w.photo }} resizeMethod="resize" fadeDuration={0} style={[s.preview, { borderRadius: w.radius }]} />
              : <View style={[s.preview, { backgroundColor: w.bg, opacity: Math.max(0.25, w.alpha / 255), borderRadius: w.radius }]} />}
            <View style={[s.preview, { borderRadius: w.radius, backgroundColor: 'rgba(0,0,0,0.38)', borderWidth: 1, borderColor: 'rgba(255,255,255,0.25)' }]} pointerEvents="none" />
            <View style={[s.previewTxt, { position: 'absolute', top: 16, left: 16, right: 16 }]} pointerEvents="none">
              <Text style={{ color: w.text, opacity: 0.75, fontSize: 10.5 }}>{['٢٥ فبراير', w.showHijri !== false ? '٧ رمضان' : ''].filter(Boolean).join('  •  ')}</Text>
              <Text style={{ color: w.text, fontSize: 24, fontFamily: w.font === 'ruqaa' ? 'Ruqaa' : w.font === 'amiri' ? 'Amiri' : 'UIBold' }}>الظهر</Text>
              <Text style={{ color: w.accent, fontSize: 12, fontWeight: '700' }}>العشاء خلال 1:23:45</Text>
              <Text style={{ color: w.text, opacity: 0.7, fontSize: 11 }}>{w.showCity !== false ? (dCity === 'en' ? 'Cairo' : 'القاهرة') : ''}</Text>
            </View>
          </View>
        </Card>

        <Card>
          <Text style={s.lbl}>الكارت — دوس على الاسم وهو يطلب منك تأكيد الحط</Text>
          <View style={s.wrap}>
            {WIDGETS.map((it) => <Chip key={it.id} label={it.name} onPress={() => { pinWidget(it.id); }} />)}
          </View>
          <Text style={{ color: colors.muted, fontSize: 11, textAlign: 'right', marginTop: 4 }}>لو الجهاز مش بيدعم الإضافة من جوه التطبيق، ضيفه من قائمة الويدجت في الشاشة الرئيسية.</Text>

          <Text style={s.lbl}>لون الكارت</Text>
          <ColorPicker value={w.bg} presets={BG} onChange={(c) => editW((x) => { x.bg = c; })} />

          <Text style={s.lbl}>الشفافية: {Math.round((w.alpha / 255) * 100)}%</Text>
          <Slider value={w.alpha / 255} onChange={(v) => editW((x) => { x.alpha = Math.max(0, Math.round(v * 255)); })} track={['rgba(255,255,255,0.15)', colors.primary]} />
          <View style={s.wrap}>
            <Chip label="شفاف تمامًا" on={w.alpha < 12} onPress={() => editW((x) => { x.alpha = 0; })} />
            <Chip label="معتم" on={w.alpha >= 12} onPress={() => editW((x) => { x.alpha = 235; })} />
          </View>

          <Text style={s.lbl}>اللي يظهر في السطر</Text>
          <ToggleRow label="المدينة" value={w.showCity !== false} onChange={(v) => editW((x) => { x.showCity = v; })} />
          <ToggleRow label="التاريخ الهجري" value={w.showHijri !== false} onChange={(v) => editW((x) => { x.showHijri = v; })} />
          <ToggleRow label="التاريخ الميلادي" value={w.showGreg !== false} onChange={(v) => editW((x) => { x.showGreg = v; })} />
          <ToggleRow label="درجة الحرارة والأيقونة" value={w.showWeather !== false} onChange={(v) => editW((x) => { x.showWeather = v; })} />

          <Chip label={dirty ? 'حفظ التعديلات' : 'محفوظ'} on={dirty} onPress={() => { if (dirty) saveW(); }} style={{ alignSelf: 'flex-end', marginTop: 12, opacity: dirty ? 1 : 0.55 }} />
          {dirty && <Text style={{ color: colors.muted, fontSize: 11.5, textAlign: 'right', marginTop: 6 }}>التعديلات مش هتظهر على الويدجت غير بعد ما تدوس حفظ.</Text>}
        </Card>

        <Card>
          <TouchableOpacity activeOpacity={0.85} onPress={() => setWMore(!wMore)} style={{ flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between' }}>
            <Text style={{ color: colors.text, fontSize: 15, fontWeight: '700' }}>المزيد</Text>
            <Text style={{ color: colors.muted, fontSize: 13 }}>{wMore ? 'إخفاء ▴' : 'لون الخط، الصورة، الزوايا، الأيقونات، الخط ▾'}</Text>
          </TouchableOpacity>
          {wMore && (<>
            <Text style={s.lbl}>صورة خلفية للويدجت</Text>
            <View style={s.wrap}>
              <Chip label={photoBusy ? 'جاري التجهيز...' : w.photo ? 'تغيير الصورة' : 'اختيار صورة من الجوال'} on onPress={pickWidgetPhoto} />
              {!!w.photo && <Chip label="إزالة الصورة" onPress={clearWidgetPhoto} />}
            </View>
            {!!w.photo && (
              <View style={{ marginTop: 10, marginBottom: 6 }}>
                <Text style={s.lbl}>قصّ الصورة</Text>
                <PhotoCrop uri={w.photo} radius={w.radius} zoom={w.photoZoom || 1} cx={w.photoX ?? 0.5} cy={w.photoY ?? 0.5}
                  onChange={(z, x, y) => editW((d) => { d.photoZoom = z; d.photoX = x; d.photoY = y; })} />
              </View>
            )}
            <Text style={s.lbl}>لون الخط</Text>
            <ColorPicker value={w.text} presets={TXT} onChange={(c) => editW((x) => { x.text = c; })} />
            <ToggleRow label="ألوان تتأقلم مع الخلفية (أسود أو أبيض حسب الصورة)" value={w.auto !== false} onChange={(v) => editW((x) => { x.auto = v; })} />
            <Text style={s.lbl}>لون التمييز (الصلاة القادمة)</Text>
            <ColorPicker value={w.accent} presets={ACC} onChange={(c) => editW((x) => { x.accent = c; })} />
            <Text style={s.lbl}>استدارة الزوايا: {w.radius}</Text>
            <Slider value={w.radius / 48} onChange={(v) => editW((x) => { x.radius = Math.round(v * 48); })} track={['rgba(255,255,255,0.15)', colors.primary]} />
            <Text style={s.lbl}>شكل الأيقونات</Text>
            <View style={s.wrap}>
              <Chip label="بلون التمييز" on={(w.iconStyle || 'accent') === 'accent'} onPress={() => editW((x) => { x.iconStyle = 'accent'; })} />
              <Chip label="بلون النص" on={w.iconStyle === 'text'} onPress={() => editW((x) => { x.iconStyle = 'text'; })} />
              <Chip label="بدون أيقونات" on={w.iconStyle === 'none'} onPress={() => editW((x) => { x.iconStyle = 'none'; })} />
            </View>
            <Text style={s.lbl}>خط اسم الصلاة</Text>
            <View style={s.wrap}>
              <Chip label="المرعي" on={(w.font || 'almarai') === 'almarai'} onPress={() => editW((x) => { x.font = 'almarai'; })} />
              <Chip label="رقعة" on={w.font === 'ruqaa'} onPress={() => editW((x) => { x.font = 'ruqaa'; })} />
              <Chip label="أميري" on={w.font === 'amiri'} onPress={() => editW((x) => { x.font = 'amiri'; })} />
            </View>
            <Text style={{ color: colors.muted, fontSize: 11, textAlign: 'right', marginTop: 4 }}>التلات خطوط مجانية برخصة OFL ومرفقة مع التطبيق.</Text>
            <Text style={s.lbl}>لغة اسم المدينة</Text>
            <View style={s.wrap}>
              <Chip label="عربي" on={dCity === 'ar'} onPress={() => { setDCity('ar'); setDirty(true); }} />
              <Chip label="English" on={dCity === 'en'} onPress={() => { setDCity('en'); setDirty(true); }} />
            </View>

            <Text style={s.lbl}>بطاقة المواقيت</Text>
            <ToggleRow label="الأيقونات" value={w.showIcons !== false} onChange={(v) => editW((x) => { x.showIcons = v; })} />
            <ToggleRow label="عدّاد تنازلي بدل الساعة" value={w.countdown !== false} onChange={(v) => editW((x) => { x.countdown = v; })} />
            <ToggleRow label="تمييز الصلاة القادمة باللون" value={w.highlight !== false} onChange={(v) => editW((x) => { x.highlight = v; })} />
            <Text style={s.lbl}>الصلوات اللي تظهر في الشريط السفلي</Text>
            <View style={s.wrap}>
              {PRAYER_ROWS.map((p) => (
                <Chip key={p.k} label={p.l} on={(w.rowOn || {})[p.k] !== false} onPress={() => editW((x) => { const cur: any = { ...(x.rowOn || {}) }; cur[p.k] = cur[p.k] === false; x.rowOn = cur; })} />
              ))}
            </View>
            <Text style={s.lbl}>لون أيقونات بطاقة المواقيت</Text>
            <ColorPicker value={w.iconTint || w.accent} presets={ACC} onChange={(c) => editW((x) => { x.iconTint = c; })} />
            <Text style={s.lbl}>لون خلفية بطاقة المواقيت</Text>
            <ColorPicker value={w.prayBg || '#0B0B0E'} presets={BG} onChange={(c) => editW((x) => { x.prayBg = c; })} />
            <Text style={s.lbl}>استدارة بطاقة المواقيت: {w.prayRadius ?? 36}</Text>
            <Slider value={(w.prayRadius ?? 36) / 48} onChange={(v) => editW((x) => { x.prayRadius = Math.round(v * 48); })} track={['rgba(255,255,255,0.15)', colors.primary]} />

            <Text style={s.lbl}>كارت العدّاد الكبير</Text>
            <ToggleRow label="اسم الصلاة بخط الرقعة فوق العدّاد" value={w.showDay !== false} onChange={(v) => editW((x) => { x.showDay = v; })} />
            <ToggleRow label="الأيقونات (المنبه والدبوس)" value={w.showIcons !== false} onChange={(v) => editW((x) => { x.showIcons = v; })} />
            <Text style={s.lbl}>لون كارت العدّاد</Text>
            <ColorPicker value={w.markBg || '#1B3560'} presets={BG} onChange={(c) => editW((x) => { x.markBg = c; })} />
            <Text style={s.lbl}>استدارة كارت العدّاد: {w.markRadius ?? 34}</Text>
            <Slider value={(w.markRadius ?? 34) / 48} onChange={(v) => editW((x) => { x.markRadius = Math.round(v * 48); })} track={['rgba(255,255,255,0.15)', colors.primary]} />
            <Text style={{ color: colors.muted, fontSize: 11, textAlign: 'right', marginTop: 6 }}>لون الخلفية والخط والتمييز والشفافية من فوق بتنطبق على كل الكروت. لو الشفافية صفر، الكارت مش بيرسم أي خلفية والكلام بيبقى أبيض بظل.</Text>
          </>)}
        </Card>

        </>)}

        {tab === 'alerts' && (<>
        <Section icon="checkCircle">الصلاحيات</Section>
        <Card>
          <TouchableOpacity onPress={openPermissionsScreen} activeOpacity={0.8} style={{ flexDirection: 'row-reverse', alignItems: 'center', gap: 12 }}>
            <Icon name="checkCircle" size={22} color={colors.gold} />
            <View style={{ flex: 1 }}>
              <Text style={{ color: colors.text, fontSize: 15.5, fontWeight: '600', textAlign: 'right' }}>صلاحيات بصيرة</Text>
              <Text style={{ color: colors.muted, fontSize: 12.5, marginTop: 4, textAlign: 'right', lineHeight: 19 }}>
                {!perm
                  ? 'بنجهّز الحالة…'
                  : perm.ok === perm.total
                    ? 'ممنوحة كلها'
                    : `${arNum(perm.ok)} من ${arNum(perm.total)} مفتوحة · ${perm.missing[0]} ناقصة`}
              </Text>
            </View>
            <Icon name="chevL" size={16} color={colors.muted} />
          </TouchableOpacity>
        </Card>

        <Section icon="volume">التنبيهات والأذان</Section>
        <Card>
          <ToggleRow label="تنبيهات الأذان" value={st.alertsOn} onChange={(v) => commit((x) => { x.alertsOn = v; })} />
          <ToggleRow label="عدّاد الصلاة القادمة في الإشعارات" value={st.statusNotif} onChange={(v) => commit((x) => { x.statusNotif = v; })} />
          <ToggleRow label="تذكير كل ٥ دقائق لحد ما تسجّل الصلاة" value={st.nudge !== false} onChange={(v) => commit((x) => { x.nudge = v; })} />
          <ToggleRow label="الأذان يعدّي وضع عدم الإزعاج" value={st.dndBypass !== false} onChange={(v) => { commit((x) => { x.dndBypass = v; }); setTimeout(() => { reschedule(); }, 400); }} />
          <Text style={{ color: colors.muted, fontSize: 11, textAlign: 'right', marginTop: 2 }}>ده بيسمح لإشعار الأذان بس إنه يعدّي. التطبيق مش بيغيّر وضع عدم الإزعاج ولا صوت الموبايل، ولو الوضع «صامت تام» مفيش حاجة بتعدّي.</Text>
          <AlarmVolumeNote />
          <ToggleRow label="قفل الشاشة عند دخول الوقت" value={!!st.lock} onChange={(v) => commit((x) => { x.lock = v; })} />
          {!!st.lock && <Stepper label="يقفل لوحده بعد (دقيقة)" value={st.lockMin ?? 10} min={1} max={60} step={1} onChange={(v) => commit((x) => { x.lockMin = v; })} />}
          {!!st.lock && <Stepper label="عدد مرات التأجيل" value={st.lockSnooze ?? 2} min={0} max={5} step={1} onChange={(v) => commit((x) => { x.lockSnooze = v; })} />}
          {!!st.lock && !overlayOk && (
            <View style={{ marginTop: 4 }}>
              <Text style={s.hint}>من غير إذن «العرض فوق التطبيقات» هيظهر كإشعار فقط، وفوق باقي البرامج محتاج الإذن.</Text>
              <Chip label="السماح بالعرض فوق التطبيقات" on onPress={openOverlaySettings} style={{ alignSelf: 'flex-end', marginTop: 6 }} />
            </View>
          )}
          {!!st.lock && <Chip label="تجربة القفل" onPress={testLock} style={{ alignSelf: 'flex-end', marginTop: 6 }} />}
          {!dndOk && (
            <View style={{ marginTop: 10 }}>
              <Text style={s.hint}>عشان الأذان يسمع في الوضع الصامت، اسمح للتطبيق بتجاوز «عدم الإزعاج».</Text>
              <Chip label="السماح بتجاوز الصامت" on onPress={openDndSettings} style={{ alignSelf: 'flex-end', marginTop: 6 }} />
            </View>
          )}
          {!exact && (
            <View style={{ marginTop: 6 }}>
              <Text style={s.hint}>لضبط الأذان على الدقيقة، اسمح للتطبيق بـ «المنبهات والتذكيرات».</Text>
              <Chip label="فتح الإعدادات" on onPress={openExactAlarmSettings} style={{ alignSelf: 'flex-end', marginTop: 6 }} />
            </View>
          )}
          <View style={{ marginTop: 6 }}>
            <Text style={s.hint}>عشان الأذان والأذكار يشتغلوا والتطبيق مقفول، اسمح للتطبيق يشتغل في الخلفية وفعّل «التشغيل التلقائي / إطلاق التطبيق» (على هواوي: إدارة التطبيقات ثم تشغيل يدوي واختر الكل).</Text>
            <View style={{ flexDirection: 'row-reverse', gap: 8, marginTop: 6, flexWrap: 'wrap' }}>
              {!isIgnoringBattery() && <Chip label="السماح في الخلفية" on onPress={openBatterySettings} />}
              <Chip label="التشغيل التلقائي" on onPress={showAutostartGuide} />
              <Chip label="شغّل الأذان في الخلفية" on onPress={openBackgroundGuide} />
              <Chip label="كل الصلاحيات" on onPress={openPermissionsScreen} />
            </View>
          </View>
          <Text style={s.lbl}>صوت أذان الفجر</Text>
          <SoundChips keys={['fajr']} current={st.sound.fajr} />
          <Text style={s.lbl}>صوت أذان باقي الصلوات</Text>
          <SoundChips keys={['dhuhr', 'asr', 'maghrib', 'isha']} current={st.sound.dhuhr} />
          <Text style={{ color: colors.muted, fontSize: 11, textAlign: 'right', marginTop: 4 }}>
            الافتراضي: الشيخ ياسر الدوسري. اللي تختاره بيتحفظ مع إعداداتك وبييجي معاك في النسخة الاحتياطية.
          </Text>
          <TouchableOpacity onPress={addSound} style={s.addSound}>
            <Icon name="plus" size={18} color={colors.text} />
            <Text style={{ color: colors.text, fontSize: 14 }}>إضافة أذان من الجوال (ملف صوت)</Text>
          </TouchableOpacity>
          {customList.map((c) => (
            <TouchableOpacity key={c.id} onPress={() => removeSound(c.id)} style={s.customRow}>
              <Icon name="close" size={16} color={colors.muted} />
              <Text style={{ color: colors.muted, fontSize: 13 }}>حذف: {c.label}</Text>
            </TouchableOpacity>
          ))}
          <Text style={s.lbl}>تنبيه كل صلاة</Text>
          {PRAYER_KEYS.map((k) => <ToggleRow key={k} label={PRAYER_NAMES[k]} value={st.alert[k]} onChange={(v) => commit((x) => { x.alert[k] = v; })} />)}
          <Stepper label="تذكير قبل الصلاة (دقيقة، 0 = إيقاف)" value={st.preMin} min={0} max={60} step={5} onChange={(v) => commit((x) => { x.preMin = v; })} />
          <ToggleRow label="الإقامة بعد الأذان (رسالة وعدّاد، والقفل يبدأ بعدها)" value={st.iqamaOn !== false} onChange={(v) => commit((x) => { x.iqamaOn = v; })} />
          {st.iqamaOn !== false && (
            <View style={{ marginTop: 10 }}>
              <Text style={s.sndName}>صوت الإقامة بصوت مشاري راشد</Text>
              <View style={{ marginTop: 8 }}>
                <Segmented items={[{ id: 'on', label: 'تفعيل' }, { id: 'off', label: 'إيقاف' }]} value={st.iqamaSound ? 'on' : 'off'} onChange={(v) => commit((x) => { x.iqamaSound = v === 'on'; })} />
              </View>
              <View style={[s.sndRow, { marginTop: 8 }]}>
                <TouchableOpacity onPress={() => togglePreview('iqama_1')} activeOpacity={0.85} style={[s.sndBtn, { borderWidth: 1, borderColor: colors.glassBorder }]}>
                  <Icon name={prev === 'iqama_1' ? 'close' : 'volume'} size={14} color={colors.text} />
                  <Text style={{ color: colors.text, fontSize: 12.5, fontWeight: '700' }}>{prev === 'iqama_1' ? 'إيقاف' : 'تجربة الصوت'}</Text>
                </TouchableOpacity>
                <Text style={s.sndName}>يشتغل وقت الإقامة بعد الأذان</Text>
              </View>
            </View>
          )}
          {st.iqamaOn !== false && (['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] as const).map((k) => (
            <Stepper key={k} label={`إقامة ${PRAYER_NAMES[k]} بعد الأذان (دقيقة)`} value={st.iqamaMins?.[k] ?? 15} min={1} max={60} step={1} onChange={(v) => commit((x) => { x.iqamaMins = { ...(x.iqamaMins || {}), [k]: v } as any; })} />
          ))}
        </Card>

        </>)}

        {tab === 'times' && (<>
        <Section icon="clock">حساب المواقيت</Section>
        <Card>
          <Text style={s.lbl}>طريقة الحساب</Text>
          <View style={s.wrap}>{METHODS.map((m) => <Chip key={m.id} label={m.label} on={st.method === m.id} onPress={() => commit((x) => { x.method = m.id; })} />)}</View>
          <Text style={s.lbl}>المذهب (للعصر)</Text>
          <View style={s.wrap}>
            <Chip label="الجمهور (شافعي/مالكي/حنبلي)" on={st.madhab === 'shafi'} onPress={() => commit((x) => { x.madhab = 'shafi'; })} />
            <Chip label="حنفي" on={st.madhab === 'hanafi'} onPress={() => commit((x) => { x.madhab = 'hanafi'; })} />
          </View>
          <Text style={s.lbl}>ضبط الدقائق لكل صلاة</Text>
          {PRAYER_KEYS.map((k) => (
            <Stepper key={k} label={PRAYER_NAMES[k]} value={st.adjust[k]} min={-30} max={30} fmt={(v) => (v > 0 ? `+${v}` : String(v)) + ' د'} onChange={(v) => commit((x) => { x.adjust[k] = v; })} />
          ))}
        </Card>

        </>)}

        {tab === 'more' && (<>
        <Section icon="info">معلومات</Section>
        <Card>
          <Text style={s.ver}>الإصدار {Application.nativeApplicationVersion || '—'} (كود {Application.nativeBuildVersion || '—'})</Text>
          {(stats.downloads || stats.installs) ? (
            <Text style={s.ver}>التحميلات {fmt(stats.downloads)} · التثبيتات {fmt(stats.installs)}</Text>
          ) : null}
        </Card>
        <Section icon="checkCircle">النسخة الاحتياطية</Section>
        <Card>
          <ToggleRow label="حفظ نسخة احتياطية" sub="الملف بيتحفظ في Documents/بصيرة ويفضل بعد مسح التطبيق" value={backupOn} onChange={async (v) => { setBackupOn(v); await AsyncStorage.setItem('backup-on', v ? '1' : '0').catch(() => {}); }} />
          <Text style={s.lbl}>الباسكي</Text>
          <View style={{ flexDirection: 'row-reverse', alignItems: 'center', gap: 8 }}>
            <TextInput value={pass} onChangeText={setPass} placeholder="الباسكي" placeholderTextColor={colors.muted} secureTextEntry={!showPass} autoCorrect={false} autoCapitalize="none" style={[s.input, { flex: 1 }]} textAlign="right" />
            <TouchableOpacity onPress={() => setShowPass(!showPass)} hitSlop={10} style={{ padding: 8 }}>
              <Text style={{ color: colors.gold, fontSize: 12 }}>{showPass ? 'اخفي' : 'بيّن'}</Text>
            </TouchableOpacity>
          </View>
          <TextInput value={pass2} onChangeText={setPass2} placeholder="تأكيد الباسكي" placeholderTextColor={colors.muted} secureTextEntry={!showPass} autoCorrect={false} autoCapitalize="none" style={s.input} textAlign="right" />
          <Text style={s.hint}>الباسكي بيتحفظ على الجهاز ده بس، مقفول بمفتاح الأمان بتاع التليفون، علشان النسخة تفضل تتحدّث لوحدها. مش بيتكتب في ملف النسخة. لو مسحت التطبيق هيطلب منك الباسكي تاني، ولو نسيته مفيش طريقة ترجّع البيانات. ٨ حروف على الأقل.</Text>
          <View style={{ flexDirection: 'row-reverse', gap: 8, marginTop: 8, flexWrap: 'wrap' }}>
            <Chip label={busyBk ? '...' : 'احفظ الباسكي واعمل نسخة'} on onPress={savePasskey} />
            <Chip label="استرجاع بالباسكي" onPress={doRestore} />
            <Chip label={hasStorageAccess() ? 'الوصول للملفات: مفعّل' : 'اسمح بالوصول للملفات'} on={hasStorageAccess()} onPress={async () => { if (Number(Platform.Version) >= 30) openStorageSettings(); else { try { await PermissionsAndroid.requestMultiple([PermissionsAndroid.PERMISSIONS.READ_EXTERNAL_STORAGE, PermissionsAndroid.PERMISSIONS.WRITE_EXTERNAL_STORAGE]); } catch {} } }} />
          </View>
        </Card>
        <Section icon="checkCircle">تشفير بياناتك على الجهاز</Section>
        <Card>
          {!enc ? <Text style={s.hint}>بنفحص...</Text> : enc.unreadable > 0 ? (
            <Text style={[s.hint, { color: '#E2765E' }]}>{enc.unreadable.toLocaleString('ar-EG')} عنصر مشفّر ومش قادرين نفتحه (مفتاح الأمان اتغيّر على التليفون). اللي مش مفتوح بيظهر كأنه فاضي. استرجع من النسخة الاحتياطية بالباسكي.</Text>
          ) : enc.native && enc.plain === 0 ? (
            <Text style={s.hint}>كل بياناتك المحفوظة على الجهاز ({enc.sealed.toLocaleString('ar-EG')} عنصر) مشفّرة بمفتاح الأمان بتاع التليفون.</Text>
          ) : !enc.native ? (
            <Text style={[s.hint, { color: '#E2765E' }]}>التشفير مش شغّال على التليفون ده: مفتاح الأمان مش متاح. بياناتك شغّالة وسليمة بس مخزّنة من غير تشفير. النسخة الاحتياطية بالباسكي لسه مشفّرة.</Text>
          ) : (
            <>
              <Text style={[s.hint, { color: '#E2765E' }]}>{enc.plain.toLocaleString('ar-EG')} عنصر لسه مش مشفّر ({enc.sealed.toLocaleString('ar-EG')} مشفّر). بياناتك سليمة ومقروءة.</Text>
              <Chip label="جرّب التشفير تاني" onPress={retryEnc} />
            </>
          )}
        </Card>
        <Section icon="checkCircle">سجل التشغيل</Section>
        <Card>
          <Text style={s.hint}>آخر خطوات الإقلاع بالثواني. لو التطبيق اتأخر أو وقف قبل ما يفتح، السجل هنا بيقول على أي خطوة وقف.</Text>
          <View style={{ flexDirection: 'row-reverse', gap: 8, marginTop: 10, flexWrap: 'wrap' }}>
            <Chip label="افتح سجل التشغيل" on onPress={openBootLog} />
          </View>
        </Card>
        <Section icon="grid">تشخيص الويدجت</Section>        <Card>
          <Text style={s.hint}>لو ويدجت قال «Problem loading widget» أو وقف عن التحديث، السجل هنا بيقول آخر مرة اتحدّث فيها فعلاً وإيه الخطأ اللي حصل. فيه زرار مشاركة يبعت السجل على الطول.</Text>
          <View style={{ flexDirection: 'row-reverse', gap: 8, marginTop: 10, flexWrap: 'wrap' }}>
            <Chip label="افتح السجل" on onPress={openDiag} />
            <Chip label="امسح السجل" onPress={() => { clearWidgetLog(); setDiag(null); }} />
          </View>
        </Card>
        <TouchableOpacity activeOpacity={0.85} onPress={() => Linking.openURL('https://www.facebook.com/ibrahim.sobhy.5099?mibextid=ZbWKwL').catch(() => {})} style={s.devBtn}>
          <Icon name="heart" size={18} color={colors.bgTop} />
          <Text style={s.devTxt}>تواصل مع المطور</Text>
        </TouchableOpacity>
        <TouchableOpacity activeOpacity={0.7} onPress={() => showDialog({
          title: 'التراخيص',
          body: 'نص القرآن: Tanzil.net (رسم عثماني). خط المصحف: Amiri Quran (SIL OFL).\n\nالأذان ١ و٢: CC0 (Aishatu98, Adam-synagda). الأذان ٣ و٤: CC BY-SA 4.0 (Andrewler, Aaqib Azeez/Atcovi) عبر Wikimedia Commons.\n\nأصوات الأذكار: CC0 (ibrahim_baig, Freesound).\n\nتلاوات القرآن: islamic.network و mp3quran.net.\n\nبيانات الطقس: Open-Meteo.com (CC BY 4.0).',
          icon: 'info',
        })} style={s.licRow}>
          <Text style={s.licTxt}>التراخيص</Text>
        </TouchableOpacity>
        </>)}
      </ScrollView>
      <Modal visible={diagOpen} transparent animationType="slide" onRequestClose={() => setDiagOpen(false)}>
        <View style={s.diagWrap}>
          <View style={s.diagCard}>
            <Text style={s.diagTitle}>تشخيص الويدجت</Text>
            <ScrollView style={{ maxHeight: 360 }}>
              <Text style={s.diagBody}>{diagText()}</Text>
            </ScrollView>
            <View style={{ flexDirection: 'row-reverse', gap: 8, marginTop: 12 }}>
              <Chip label="شارك السجل" on onPress={() => { Share.share({ message: diagText() }).catch(() => {}); }} />
              <Chip label="إغلاق" onPress={() => setDiagOpen(false)} />
            </View>
          </View>
        </View>
      </Modal>
    </Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { padding: 20, paddingTop: 56, paddingBottom: 150 },
  tabs: { flexDirection: 'row-reverse', gap: 8, paddingVertical: 4 },
  tab: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6, paddingHorizontal: 14, paddingVertical: 9, borderRadius: 20, borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  sndRow: { flexDirection: 'row', alignItems: 'center', gap: 10, paddingVertical: 9, paddingHorizontal: 12, borderRadius: 16, borderWidth: 1, borderColor: colors.glassBorder, marginBottom: 8 },
  sndName: { flex: 1, color: colors.text, fontSize: 15, textAlign: 'right' },
  sndBtn: { flexDirection: 'row', alignItems: 'center', gap: 6, paddingHorizontal: 12, paddingVertical: 8, borderRadius: 14 },
  sndPlay: { width: 38, height: 38, borderRadius: 19, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder },
  wrap: { flexDirection: 'row-reverse', flexWrap: 'wrap', gap: 8, marginBottom: 6 },
  lbl: { color: colors.muted, textAlign: 'right', marginTop: 12, marginBottom: 8, fontSize: 14 },
  input: { backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, borderRadius: 14, paddingHorizontal: 12, paddingVertical: 10, color: colors.text, fontSize: 14, marginTop: 6 },
  hint: { color: colors.muted, textAlign: 'right', fontSize: 12, marginTop: 8, lineHeight: 19 },
  devBtn: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'center', gap: 8, backgroundColor: colors.gold, paddingVertical: 14, borderRadius: 18, marginTop: 4 },
  devTxt: { color: colors.bgTop, fontSize: 16, fontWeight: '700' },
  licRow: { alignItems: 'center', paddingVertical: 14, marginTop: 6 },
  licTxt: { color: colors.muted, fontSize: 12.5 },
  ver: { color: colors.text, textAlign: 'center', fontSize: 15, fontWeight: '600' },
  diagWrap: { flex: 1, backgroundColor: 'rgba(0,0,0,0.62)', justifyContent: 'flex-end' },
  diagCard: { backgroundColor: colors.bgTop, borderTopLeftRadius: 22, borderTopRightRadius: 22, padding: 18, paddingBottom: 26, borderWidth: 1, borderColor: colors.glassBorder },
  diagTitle: { color: colors.text, fontSize: 16, fontWeight: '700', textAlign: 'right', marginBottom: 10 },
  diagBody: { color: colors.muted, fontSize: 11.5, lineHeight: 17, textAlign: 'left' },
  shapeRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 10, paddingVertical: 10, paddingHorizontal: 12, borderRadius: 14, borderWidth: 1, borderColor: colors.glassBorder, marginBottom: 8 },
  shapeDot: { width: 20, height: 20, borderRadius: 10, borderWidth: 1.4, borderColor: colors.glassBorder, alignItems: 'center', justifyContent: 'center' },
  shapeName: { color: colors.text, fontSize: 14.5, fontWeight: '600' },
  shapeSub: { color: colors.muted, fontSize: 11.5, marginTop: 2, textAlign: 'right' },
  theme: { alignItems: 'center', padding: 6, borderRadius: 14, borderWidth: 2, width: 82 },
  themeThumb: { width: 64, height: 46, borderRadius: 10, borderWidth: 1, overflow: 'hidden' },
  themeDot: { width: 44, height: 44, borderRadius: 22, borderWidth: 2, alignItems: 'center', justifyContent: 'center' },
  preview: { position: 'absolute', top: 0, left: 0, right: 0, height: 120 },
  addSound: { flexDirection: 'row-reverse', alignItems: 'center', gap: 8, alignSelf: 'flex-end', marginTop: 12, paddingHorizontal: 14, paddingVertical: 9, borderRadius: 18, borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  customRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6, alignSelf: 'flex-end', marginTop: 6 },
  previewTxt: { height: 120, alignItems: 'center', justifyContent: 'center', marginBottom: 4 },
}));
