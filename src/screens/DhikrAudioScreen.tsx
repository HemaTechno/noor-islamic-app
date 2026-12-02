import React from 'react';
import { View, Text, ScrollView, StyleSheet, Switch, TouchableOpacity } from 'react-native';
import * as Haptics from 'expo-haptics';
import { Glass } from '../components/Glass';
import { Icon } from '../components/Icon';
import { colors, lazyStyles } from '../theme';
import { DHIKR_CLIPS, DhikrAudioItem } from '../settings';
import { useSettings } from '../useSettings';
import { previewSound, testDhikr } from '../native';

const STEPS = [5, 10, 15, 30, 45, 60, 90, 120, 180, 240];

export default function DhikrAudioScreen() {
  const [cfg, commit] = useSettings();
  const items = cfg.dhikrAudio || [];

  const patch = (id: string, fn: (x: DhikrAudioItem) => void) => {
    commit((x) => {
      const list = x.dhikrAudio || (x.dhikrAudio = DHIKR_CLIPS.map((c) => ({ id: c.id, on: false, everyMin: 60, loud: false })));
      let it = list.find((i: DhikrAudioItem) => i.id === id);
      if (!it) { it = { id, on: false, everyMin: 60, loud: false }; list.push(it); }
      fn(it);
    });
    Haptics.selectionAsync();
  };

  return (
    <ScrollView contentContainerStyle={s.wrap}>
      <Glass style={s.intro}>
        <Icon name="volume" size={20} color={colors.gold} />
        <Text style={s.introTxt}>
          أصوات ذكر قصيرة بتتسمع من غير إنترنت. اختار كل ذكر وكل قد إيه يتكرر، وخليه صامت لو مش عايز صوت.
        </Text>
      </Glass>

      {DHIKR_CLIPS.map((c) => {
        const it = items.find((i: DhikrAudioItem) => i.id === c.id) || { id: c.id, on: false, everyMin: 60, loud: false };
        const stepIdx = Math.max(0, STEPS.indexOf(it.everyMin) >= 0 ? STEPS.indexOf(it.everyMin) : STEPS.findIndex((v) => v >= it.everyMin));
        return (
          <Glass key={c.id} style={[s.card, it.on && { borderColor: colors.primary }]}>
            <View style={s.head}>
              <Switch
                value={it.on}
                onValueChange={(v) => patch(c.id, (x) => { x.on = v; if (v) x.loud = true; })}
                trackColor={{ true: colors.primary, false: 'rgba(128,128,128,0.35)' }}
                thumbColor="#fff"
              />
              <Text style={s.title} numberOfLines={2} maxFontSizeMultiplier={1.15}>{c.text}</Text>
              <TouchableOpacity onPress={() => { testDhikr(c.clip, 'ذكر', c.text); Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success); }} style={s.play} hitSlop={8}>
                <Icon name="volume" size={17} color={colors.gold} />
              </TouchableOpacity>
            </View>

            {it.on && (
              <>
                <View style={s.row}>
                  <TouchableOpacity
                    onPress={() => patch(c.id, (x) => { x.everyMin = STEPS[Math.max(0, stepIdx - 1)]; })}
                    style={s.stepBtn} hitSlop={8}>
                    <Icon name="minus" size={16} color={colors.text} />
                  </TouchableOpacity>
                  <Text style={s.stepTxt}>كل {it.everyMin} دقيقة</Text>
                  <TouchableOpacity
                    onPress={() => patch(c.id, (x) => { x.everyMin = STEPS[Math.min(STEPS.length - 1, stepIdx + 1)]; })}
                    style={s.stepBtn} hitSlop={8}>
                    <Icon name="plus" size={16} color={colors.text} />
                  </TouchableOpacity>
                </View>
                <View style={s.row}>
                  <Switch
                    value={it.loud}
                    onValueChange={(v) => patch(c.id, (x) => { x.loud = v; })}
                    trackColor={{ true: colors.gold, false: 'rgba(128,128,128,0.35)' }}
                    thumbColor="#fff"
                  />
                  <Text style={s.sub}>{it.loud ? 'بصوت عالي (بيعدّي الصامت)' : 'صامت (بيحترم الصامت وعدم الإزعاج)'}</Text>
                </View>
              </>
            )}
          </Glass>
        );
      })}

      <Text style={s.note}>
        الأصوات من تسجيلات مجانية بترخيص Creative Commons 0 (ملك عام)، ومدمجة في التطبيق فبتشتغل أوف لاين.
      </Text>
    </ScrollView>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  wrap: { padding: 16, paddingBottom: 140 },
  intro: { flexDirection: 'row-reverse', alignItems: 'center', gap: 10, marginBottom: 14, paddingVertical: 12 },
  introTxt: { flex: 1, color: colors.muted, fontSize: 12.5, lineHeight: 20, textAlign: 'right' },
  card: { marginBottom: 10, paddingVertical: 14 },
  head: { flexDirection: 'row-reverse', alignItems: 'center', gap: 12 },
  title: { flex: 1, color: colors.text, fontSize: 16, textAlign: 'right', lineHeight: 24 },
  row: { flexDirection: 'row-reverse', alignItems: 'center', gap: 12, marginTop: 12, paddingTop: 10, borderTopWidth: StyleSheet.hairlineWidth, borderTopColor: colors.glassBorder },
  play: { width: 34, height: 34, borderRadius: 17, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  stepBtn: { width: 34, height: 34, borderRadius: 17, alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: colors.glassBorder, backgroundColor: colors.glass },
  stepTxt: { flex: 1, textAlign: 'center', color: colors.gold, fontSize: 14 },
  sub: { flex: 1, color: colors.muted, fontSize: 12.5, textAlign: 'right' },
  note: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 8, lineHeight: 18 },
}));
