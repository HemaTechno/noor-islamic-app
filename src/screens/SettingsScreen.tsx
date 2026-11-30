import React, { useEffect, useState } from 'react';
import { View, Text, ScrollView, StyleSheet, TouchableOpacity, Image } from 'react-native';
import { useAudioPlayer } from 'expo-audio';
import * as DocumentPicker from 'expo-document-picker';
import { Alert } from 'react-native';
import { ColorPicker, Slider } from '../components/ColorPicker';
import { Icon } from '../components/Icon';
import { Screen } from '../components/Glass';
import { Card, Chip, Section, Stepper, Swatch, Title, ToggleRow } from '../components/ui';
import { useSettings } from '../useSettings';
import { PRAYER_KEYS, PrayerKey } from '../settings';
import { THEMES, colors, lazyStyles } from '../theme';
import { METHODS, PRAYER_NAMES } from '../prayer';
import { SOUNDS, reschedule } from '../notifications';
import * as FileSystem from 'expo-file-system/legacy';
import { PREVIEW } from '../sounds';
import { canScheduleExact, openExactAlarmSettings, nativeImportSound } from '../native';

const BG = ['#10152E', '#0F1D3A', '#0B2B3A', '#1A1245', '#2A1250', '#3A1022', '#1B1405', '#000000', '#FFFFFF', '#0E4D3A', '#1F2937'];
const TXT = ['#FFFFFF', '#F7F5EC', '#FFD479', '#4FE3BF', '#14231F', '#FFB3C7'];
const ACC = ['#4FE3BF', '#8B7BFF', '#FFD479', '#FF7A9C', '#5AB0FF', '#B8F36B'];
const RADII = [{ v: 0, l: 'مربّع' }, { v: 16, l: 'خفيف' }, { v: 28, l: 'متوسط' }, { v: 44, l: 'دائري' }];

export default function SettingsScreen() {
  const [st, commit] = useSettings();
  const [prev, setPrev] = useState<string | null>(null);
  const customList = st.customSounds || [];
  const srcFor = (id: string | null) => (id ? (PREVIEW[id] || (customList.find((c) => c.id === id) ? { uri: customList.find((c) => c.id === id)!.uri } : null)) : null);
  const player = useAudioPlayer(srcFor(prev));
  useEffect(() => { if (prev) { player.seekTo(0); player.play(); } }, [prev]);
  const [exact, setExact] = useState(true);
  useEffect(() => { setExact(canScheduleExact()); }, []);

  const w = st.widget;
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
      if (!uri) { Alert.alert('تعذّر إضافة الملف', 'جرّب ملف صوت آخر (mp3 أو m4a).'); return; }
      const id = 'custom_' + Date.now();
      commit((x) => { x.customSounds = [...(x.customSounds || []), { id, label, uri }]; });
    } catch { Alert.alert('تعذّر إضافة الملف'); }
  };
  const pickWidgetPhoto = async () => {
    try {
      const r = await DocumentPicker.getDocumentAsync({ type: 'image/*', copyToCacheDirectory: true });
      if (r.canceled || !r.assets?.[0]) return;
      const dest = (FileSystem.documentDirectory || '') + 'widget-bg.jpg';
      try { await FileSystem.deleteAsync(dest, { idempotent: true }); } catch {}
      await FileSystem.copyAsync({ from: r.assets[0].uri, to: dest });
      commit((x) => { x.widget.photo = dest; });
      reschedule();
    } catch { Alert.alert('تعذّر اختيار الصورة', 'جرّب صورة تانية من المعرض.'); }
  };
  const clearWidgetPhoto = () => {
    commit((x) => { x.widget.photo = null; });
    reschedule();
  };
  const removeSound = (id: string) => commit((x) => {
    x.customSounds = (x.customSounds || []).filter((c) => c.id !== id);
    PRAYER_KEYS.forEach((k) => { if (x.sound[k] === id) x.sound[k] = 'adhan_1'; });
  });
  const SoundChips = ({ keys, current }: { keys: PrayerKey[]; current: string }) => (
    <View style={s.wrap}>
      {SOUNDS.map((o) => <Chip key={o.id} label={o.label} on={current === o.id} onPress={() => pickSound(keys, o.id)} />)}
      {customList.map((o) => <Chip key={o.id} label={o.label} on={current === o.id} onPress={() => pickSound(keys, o.id)} />)}
    </View>
  );

  return (
    <Screen>
      <ScrollView contentContainerStyle={s.container}>
        <Title icon="settings">الإعدادات</Title>

        <Section icon="palette">المظهر</Section>
        <Card>
          <View style={s.wrap}>
            {THEMES.map((t) => (
              <TouchableOpacity key={t.id} onPress={() => commit((x) => { x.theme = t.id; })} style={[s.theme, { borderColor: st.theme === t.id ? colors.text : 'transparent' }]}>
                <View style={[s.themeDot, { backgroundColor: t.bgMid, borderColor: t.primary }]}><View style={{ width: 14, height: 14, borderRadius: 7, backgroundColor: t.primary }} /></View>
                <Text style={{ color: colors.text, fontSize: 12, marginTop: 4 }}>{t.name}</Text>
              </TouchableOpacity>
            ))}
          </View>
        </Card>

        <Section icon="grid">الويدجت (شاشة الجهاز الرئيسية)</Section>
        <Card>
          {w.photo
            ? <Image source={{ uri: w.photo }} style={[s.preview, { borderRadius: w.radius }]} />
            : <View style={[s.preview, { backgroundColor: w.bg, opacity: Math.max(0.25, w.alpha / 255), borderRadius: w.radius }]} />}
          <View style={[s.previewTxt]} pointerEvents="none">
            <Text style={{ color: w.accent, fontSize: 14, fontWeight: '700' }}>العشاء خلال</Text>
            <Text style={{ color: w.text, fontSize: 34, fontWeight: '300' }}>1:23:45</Text>
            <Text style={{ color: w.text, opacity: 0.7, fontSize: 12 }}>{[w.showCity ? 'القاهرة' : '', w.showHijri ? '٢٠ جمادى الآخرة' : ''].filter(Boolean).join('  •  ')}</Text>
          </View>
          <View style={{ height: 8 }} />
          <Text style={s.lbl}>صورة خلفية للويدجت</Text>
          <View style={s.wrap}>
            <Chip label={w.photo ? 'تغيير الصورة' : 'اختيار صورة من الجوال'} on onPress={pickWidgetPhoto} />
            {!!w.photo && <Chip label="إزالة الصورة" onPress={clearWidgetPhoto} />}
          </View>
          {!!w.photo && <Text style={s.hint}>الصورة بتتظلل شوية عشان الأرقام والوقت يفضلوا واضحين.</Text>}
          <Text style={s.lbl}>لون الخلفية</Text>
          <ColorPicker value={w.bg} presets={BG} onChange={(c) => commit((x) => { x.widget.bg = c; })} />
          <Text style={s.lbl}>لون الخط</Text>
          <ColorPicker value={w.text} presets={TXT} onChange={(c) => commit((x) => { x.widget.text = c; })} />
          <Text style={s.lbl}>لون التمييز (الصلاة القادمة)</Text>
          <ColorPicker value={w.accent} presets={ACC} onChange={(c) => commit((x) => { x.widget.accent = c; })} />
          <Text style={s.lbl}>استدارة الزوايا: {w.radius}</Text>
          <Slider value={w.radius / 48} onChange={(v) => commit((x) => { x.widget.radius = Math.round(v * 48); })} track={['rgba(255,255,255,0.15)', colors.primary]} />
          <Text style={s.lbl}>الشفافية: {Math.round((w.alpha / 255) * 100)}%</Text>
          <Slider value={w.alpha / 255} onChange={(v) => commit((x) => { x.widget.alpha = Math.max(25, Math.round(v * 255)); })} track={['rgba(255,255,255,0.15)', colors.primary]} />
          <ToggleRow label="إظهار المدينة" value={w.showCity} onChange={(v) => commit((x) => { x.widget.showCity = v; })} />
          <ToggleRow label="إظهار التاريخ الهجري" value={w.showHijri} onChange={(v) => commit((x) => { x.widget.showHijri = v; })} />
          <Text style={s.hint}>أضف الويدجت من قائمة ويدجت الجهاز: «بصيرة» (بطاقة كاملة)، «شريط مصغّر»، أو «مربّع». التغييرات تُطبّق على الثلاثة فوراً.</Text>
        </Card>

        <Section icon="volume">التنبيهات والأذان</Section>
        <Card>
          <ToggleRow label="تنبيهات الأذان" sub="تعمل بدون إنترنت" value={st.alertsOn} onChange={(v) => commit((x) => { x.alertsOn = v; })} />
          <ToggleRow label="عدّاد الصلاة القادمة في الإشعارات" sub="إشعار ثابت بعدّاد حي" value={st.statusNotif} onChange={(v) => commit((x) => { x.statusNotif = v; })} />
          {!exact && (
            <View style={{ marginTop: 6 }}>
              <Text style={s.hint}>لضبط الأذان على الدقيقة، اسمح للتطبيق بـ «المنبهات والتذكيرات».</Text>
              <Chip label="فتح الإعدادات" on onPress={openExactAlarmSettings} style={{ alignSelf: 'flex-end', marginTop: 6 }} />
            </View>
          )}
          <Text style={s.lbl}>صوت أذان الفجر</Text>
          <SoundChips keys={['fajr']} current={st.sound.fajr} />
          <Text style={s.lbl}>صوت أذان باقي الصلوات</Text>
          <SoundChips keys={['dhuhr', 'asr', 'maghrib', 'isha']} current={st.sound.dhuhr} />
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
          <Stepper label="الإقامة بعد الأذان (دقيقة، 0 = إيقاف)" value={st.iqamaMin} min={0} max={45} step={5} onChange={(v) => commit((x) => { x.iqamaMin = v; })} />
        </Card>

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

        <Section icon="info">معلومات</Section>
        <Card>
          <Text style={s.hint}>كل شيء يعمل بدون إنترنت: المواقيت تُحسب على الجهاز، والقرآن والأذكار مضمّنة. الإنترنت يُستخدم فقط لاسم المدينة إن توفّر.</Text>
          <Text style={s.hint}>نص القرآن: Tanzil.net (رسم عثماني) — خط المصحف: Amiri Quran (SIL OFL).</Text>
          <Text style={s.hint}>الأذان ١ و٢: CC0 (Aishatu98, Adam-synagda). الأذان ٣ و٤: CC BY-SA 4.0 (Andrewler, Aaqib Azeez/Atcovi) عبر Wikimedia Commons. يمكنك إضافة أي ملف أذان من جوالك (يُحفظ على جهازك فقط).</Text>
        </Card>
      </ScrollView>
    </Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { padding: 20, paddingTop: 56, paddingBottom: 130 },
  wrap: { flexDirection: 'row-reverse', flexWrap: 'wrap', gap: 8, marginBottom: 6 },
  lbl: { color: colors.muted, textAlign: 'right', marginTop: 12, marginBottom: 8, fontSize: 14 },
  hint: { color: colors.muted, textAlign: 'right', fontSize: 12, marginTop: 8, lineHeight: 19 },
  theme: { alignItems: 'center', padding: 6, borderRadius: 14, borderWidth: 2, width: 74 },
  themeDot: { width: 44, height: 44, borderRadius: 22, borderWidth: 2, alignItems: 'center', justifyContent: 'center' },
  preview: { position: 'absolute', top: 16, left: 16, right: 16, height: 120 },
  addSound: { flexDirection: 'row-reverse', alignItems: 'center', gap: 8, alignSelf: 'flex-end', marginTop: 12, paddingHorizontal: 14, paddingVertical: 9, borderRadius: 18, borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  customRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6, alignSelf: 'flex-end', marginTop: 6 },
  previewTxt: { height: 120, alignItems: 'center', justifyContent: 'center', marginBottom: 4 },
}));
