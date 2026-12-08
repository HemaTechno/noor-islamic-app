import React, { useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet, ScrollView } from 'react-native';
import { useNavigation } from '@react-navigation/native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Icon, IconName } from '../components/Icon';
import { Glass } from '../components/Glass';
import { colors, lazyStyles } from '../theme';
import { setGuideSeen } from '../guide';

/**
 * «مرشد بصيرة» — a short walk through the app, one card at a time.
 *
 * It is a normal tab, not a wall: every step can be skipped, and once it is finished or skipped the
 * dot on the tab disappears. Nothing here is a permission request or a promise about a device.
 */
type Step = { icon: IconName; title: string; body: string };

const STEPS: Step[] = [
  {
    icon: 'mosque',
    title: 'المواقيت والأذان',
    body: 'أول تبويب فيه الصلاة القادمة والعد التنازلي ليها، محسوبة على مكانك. الأذان بيشتغل لوحده حتى لو التطبيق مقفول، بشرط إن صلاحيات الإشعارات والخلفية والمنبّهات الدقيقة تكون مفتوحة. تقدر تختار صوت الأذان من الإعدادات وتجرّبه قبل ما تعتمد عليه.',
  },
  {
    icon: 'book',
    title: 'المصحف',
    body: 'تبويب القرآن: تقرا، تسمع تلاوة، وتعمل ورد يومي بمقدار تحددّه لنفسك. فيه كمان الحفظ بالتسميع: تخفي النص وتقرا بصوتك والتطبيق يتابع الكلمات.',
  },
  {
    icon: 'heart',
    title: 'الأذكار',
    body: 'أذكار الصباح والمساء وأذكار اليوم كاملة مش مقطوعة، ومعاها عدّاد تسبيح. الأذكار شغالة بدون إنترنت.',
  },
  {
    icon: 'qibla',
    title: 'القبلة والأدوات',
    body: 'من تبويب «أدوات»: اتجاه القبلة، والسبحة، وأدوات صغيرة بتفيدك في يومك. القبلة محتاجة الموقع مفتوح.',
  },
  {
    icon: 'flame',
    title: 'الورد اليومي والمجموعات',
    body: 'تقدر تعمل مجموعة صغيرة من الأصحاب بكود بسيط. الورد اليومي بيتنقل بينكم بالدور، وكل واحد بيوصله إشعار في يومه، وفيه streak بيتكسر لو حد غاب. الكود بس هو اللي بيدخل الناس، وكل عضو بيفتح مجموعته بتوكنه.',
  },
  {
    icon: 'grid',
    title: 'الودجت',
    body: 'حط ودجت بصيرة على شاشة موبايلك: الصلاة القادمة، والورد، والأذكار. الودجت بيتحدّث لوحده مع المواقيت.',
  },
  {
    icon: 'lock',
    title: 'الإعدادات والنسخة الاحتياطية',
    body: 'من الإعدادات: الأذان والصوت، الثيم، الأيقونة، وحالة تشفير بياناتك على الجهاز. وأهم حاجة: اعمل نسخة احتياطية بباسكي من نفس الشاشة — لو حذفت التطبيق أو غيّرت موبايل، بترجع بياناتك بالباسكي ده.',
  },
];

export default function GuideScreen() {
  const nav = useNavigation<any>();
  const ins = useSafeAreaInsets();
  const [i, setI] = useState(0);
  const step = STEPS[i];
  const last = i === STEPS.length - 1;

  const finish = () => {
    setGuideSeen();
    nav.navigate('Prayer');
  };

  return (
    <View style={s.root}>
      <ScrollView contentContainerStyle={[s.scroll, { paddingTop: ins.top + 18 }]} showsVerticalScrollIndicator={false}>
        <View style={s.head}>
          <TouchableOpacity activeOpacity={0.7} onPress={finish} hitSlop={12} style={s.skipBtn}>
            <Text style={s.skip}>تخطي</Text>
          </TouchableOpacity>
          <Text style={s.headTitle}>مرشد بصيرة</Text>
        </View>

        <View style={s.dots}>
          {STEPS.map((_, n) => (
            <View key={n} style={[s.dot, n === i && s.dotOn, n < i && s.dotDone]} />
          ))}
        </View>

        <Glass style={s.card}>
          <View style={s.badge}><Icon name={step.icon} size={30} color={colors.gold} /></View>
          <Text style={s.title}>{step.title}</Text>
          <Text style={s.body}>{step.body}</Text>
        </Glass>

        <Text style={s.count}>{i + 1} من {STEPS.length}</Text>

        <TouchableOpacity style={s.primary} activeOpacity={0.85} onPress={() => { if (last) finish(); else setI(i + 1); }}>
          <Text style={s.primaryTxt}>{last ? 'خلصت، ودّيني للتطبيق' : 'التالي'}</Text>
        </TouchableOpacity>

        {i > 0 && (
          <TouchableOpacity style={s.back} activeOpacity={0.7} onPress={() => setI(i - 1)}>
            <Text style={s.backTxt}>السابق</Text>
          </TouchableOpacity>
        )}

        <Text style={s.note}>تقدر ترجع للمرشد في أي وقت من التبويب اللي فوق.</Text>
      </ScrollView>
    </View>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  root: { flex: 1 },
  scroll: { padding: 20, paddingBottom: 120 },
  head: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', marginBottom: 14 },
  headTitle: { color: colors.text, fontSize: 20, fontWeight: '700' },
  skipBtn: { paddingVertical: 4, paddingHorizontal: 6 },
  skip: { color: colors.muted, fontSize: 13.5, textDecorationLine: 'underline' },
  dots: { flexDirection: 'row-reverse', justifyContent: 'center', gap: 6, marginBottom: 14 },
  dot: { width: 7, height: 7, borderRadius: 4, backgroundColor: colors.glassBorder },
  dotOn: { backgroundColor: colors.gold, width: 18 },
  dotDone: { backgroundColor: colors.gold + '77' },
  card: { padding: 20 },
  badge: { alignSelf: 'center', width: 64, height: 64, borderRadius: 32, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.gold + '18', borderWidth: 1, borderColor: colors.gold + '55', marginBottom: 14 },
  title: { color: colors.text, fontSize: 20, fontWeight: '700', textAlign: 'center', marginBottom: 10 },
  body: { color: colors.muted, fontSize: 14.5, lineHeight: 26, textAlign: 'right', writingDirection: 'rtl' },
  count: { color: colors.muted, fontSize: 12, textAlign: 'center', marginTop: 12 },
  primary: { marginTop: 16, backgroundColor: colors.gold, paddingVertical: 15, borderRadius: 18, alignItems: 'center' },
  primaryTxt: { color: colors.bgTop, fontSize: 16, fontWeight: '700' },
  back: { alignItems: 'center', paddingVertical: 12 },
  backTxt: { color: colors.muted, fontSize: 13.5, textDecorationLine: 'underline' },
  note: { color: colors.muted, fontSize: 11, textAlign: 'center', marginTop: 10, lineHeight: 18 },
}));
