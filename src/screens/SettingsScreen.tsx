import React, { useEffect, useState } from 'react';
import { View, Text, ScrollView, StyleSheet, TouchableOpacity } from 'react-native';
import { useAudioPlayer } from 'expo-audio';
import { Screen } from '../components/Glass';
import { Card, Chip, Section, Stepper, Swatch, Title, ToggleRow } from '../components/ui';
import { useSettings } from '../useSettings';
import { PRAYER_KEYS, PrayerKey } from '../settings';
import { THEMES, colors, lazyStyles } from '../theme';
import { METHODS, PRAYER_NAMES } from '../prayer';
import { SOUNDS } from '../notifications';
import { PREVIEW } from '../sounds';
import { canScheduleExact, openExactAlarmSettings } from '../native';

const BG = ['#0F1D3A', '#0B2B3A', '#1A1245', '#2A1250', '#3A1022', '#1B1405', '#000000', '#FFFFFF', '#0E4D3A', '#1F2937'];
const TXT = ['#FFFFFF', '#F7F5EC', '#FFD479', '#4FE3BF', '#14231F', '#FFB3C7'];
const ACC = ['#4FE3BF', '#8B7BFF', '#FFD479', '#FF7A9C', '#5AB0FF', '#B8F36B'];
const RADII = [{ v: 0, l: 'مربّع' }, { v: 16, l: 'خفيف' }, { v: 28, l: 'متوسط' }, { v: 44, l: 'دائري' }];

export default function SettingsScreen() {
  const [st, commit] = useSettings();
  const [prev, setPrev] = useState<string | null>(null);
  const player = useAudioPlayer(prev ? PREVIEW[prev] : null);
  useEffect(() => { if (prev) { player.seekTo(0); player.play(); } }, [prev]);
  const [exact, setExact] = useState(true);
  useEffect(() => { setExact(canScheduleExact()); }, []);

  const w = st.widget;
  const pickSound = (keys: PrayerKey[], id: string) => {
    commit((x) => { keys.forEach((k) => { x.sound[k] = id; }); });
    if (PREVIEW[id]) { setPrev(null); setTimeout(() => setPrev(id), 60); } else { try { player.pause(); } catch {} }
  };
  const SoundChips = ({ keys, current }: { keys: PrayerKey[]; current: string }) => (
    <View style={s.wrap}>
      {SOUNDS.map((o) => <Chip key={o.id} label={o.label} on={current === o.id} onPress={() => pickSound(keys, o.id)} />)}
    </View>
  );

  return (
    <Screen>
      <ScrollView contentContainerStyle={s.container}>
        <Title>الإعدادات</Title>

        <Section>المظهر</Section>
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

        <Section>الويدجت (شاشة الجهاز الرئيسية)</Section>
        <Card>
          <View style={[s.preview, { backgroundColor: w.bg, opacity: Math.max(0.25, w.alpha / 255), borderRadius: w.radius }]} />
          <View style={[s.previewTxt]} pointerEvents="none">
            <Text style={{ color: w.accent, fontSize: 14, fontWeight: '700' }}>العشاء خلال</Text>
            <Text style={{ color: w.text, fontSize: 34, fontWeight: '300' }}>1:23:45</Text>
            <Text style={{ color: w.text, opacity: 0.7, fontSize: 12 }}>{[w.showCity ? 'القاهرة' : '', w.showHijri ? '٢٠ جمادى الآخرة' : ''].filter(Boolean).join('  •  ')}</Text>
          </View>
          <Text style={s.lbl}>لون الخلفية</Text>
          <View style={s.wrap}>{BG.map((c) => <Swatch key={c} color={c} on={w.bg === c} onPress={() => commit((x) => { x.widget.bg = c; })} />)}</View>
          <Text style={s.lbl}>لون الخط</Text>
          <View style={s.wrap}>{TXT.map((c) => <Swatch key={c} color={c} on={w.text === c} onPress={() => commit((x) => { x.widget.text = c; })} />)}</View>
          <Text style={s.lbl}>لون التمييز (الصلاة القادمة)</Text>
          <View style={s.wrap}>{ACC.map((c) => <Swatch key={c} color={c} on={w.accent === c} onPress={() => commit((x) => { x.widget.accent = c; })} />)}</View>
          <Text style={s.lbl}>شكل الزوايا</Text>
          <View style={s.wrap}>{RADII.map((r) => <Chip key={r.v} label={r.l} on={w.radius === r.v} onPress={() => commit((x) => { x.widget.radius = r.v; })} />)}</View>
          <Stepper label="الشفافية" value={Math.round((w.alpha / 255) * 100)} min={10} max={100} step={10} fmt={(v) => `${v}%`} onChange={(v) => commit((x) => { x.widget.alpha = Math.round((v / 100) * 255); })} />
          <ToggleRow label="إظهار المدينة" value={w.showCity} onChange={(v) => commit((x) => { x.widget.showCity = v; })} />
          <ToggleRow label="إظهار التاريخ الهجري" value={w.showHijri} onChange={(v) => commit((x) => { x.widget.showHijri = v; })} />
          <Text style={s.hint}>أضف الويدجت من قائمة ويدجت الجهاز: «بصيرة» (بطاقة كاملة)، «شريط مصغّر»، أو «مربّع». التغييرات تُطبّق على الثلاثة فوراً.</Text>
        </Card>

        <Section>التنبيهات والأذان</Section>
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
          <Text style={s.lbl}>تنبيه كل صلاة</Text>
          {PRAYER_KEYS.map((k) => <ToggleRow key={k} label={PRAYER_NAMES[k]} value={st.alert[k]} onChange={(v) => commit((x) => { x.alert[k] = v; })} />)}
          <Stepper label="تذكير قبل الصلاة (دقيقة، 0 = إيقاف)" value={st.preMin} min={0} max={60} step={5} onChange={(v) => commit((x) => { x.preMin = v; })} />
          <Stepper label="الإقامة بعد الأذان (دقيقة، 0 = إيقاف)" value={st.iqamaMin} min={0} max={45} step={5} onChange={(v) => commit((x) => { x.iqamaMin = v; })} />
        </Card>

        <Section>حساب المواقيت</Section>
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

        <Section>معلومات</Section>
        <Card>
          <Text style={s.hint}>كل شيء يعمل بدون إنترنت: المواقيت تُحسب على الجهاز، والقرآن والأذكار مضمّنة. الإنترنت يُستخدم فقط لاسم المدينة إن توفّر.</Text>
          <Text style={s.hint}>نص القرآن: Tanzil.net (رسم عثماني) — خط المصحف: Amiri Quran (SIL OFL).</Text>
          <Text style={s.hint}>الأذان ١ و٢: CC0 (Aishatu98, Adam-synagda). الأذان ٣ و٤: CC BY-SA 4.0 (Andrewler, Aaqib Azeez/Atcovi) عبر Wikimedia Commons. باقي الأصوات مقدّمة من المستخدم للاستخدام الشخصي.</Text>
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
  previewTxt: { height: 120, alignItems: 'center', justifyContent: 'center', marginBottom: 4 },
}));
