import { IconName } from '../components/Icon';
import React from 'react';
import { View, Text, ScrollView, StyleSheet } from 'react-native';
import { Screen } from '../components/Glass';
import { Card, Title, Stepper, ToggleRow, Section, fmtHM } from '../components/ui';
import { useSettings } from '../useSettings';
import { Reminders } from '../settings';
import { colors, lazyStyles } from '../theme';

type TimeKey = 'morning' | 'evening' | 'sleep' | 'kahf' | 'khatma';

export default function RemindersScreen() {
  const [st, commit] = useSettings();
  const r = st.reminders;

  const timed = (k: TimeKey, icon: IconName, label: string, sub: string) => (
    <Card key={k}>
      <ToggleRow label={label} icon={icon} sub={sub} value={r[k].on} onChange={(v) => commit((x) => { x.reminders[k].on = v; })} />
      {r[k].on && (
        <>
          <Stepper label="الساعة" value={r[k].hour} min={0} max={23} onChange={(v) => commit((x) => { x.reminders[k].hour = v; })} fmt={(v) => fmtHM(v, r[k].minute)} />
          <Stepper label="الدقيقة" value={r[k].minute} min={0} max={55} step={5} onChange={(v) => commit((x) => { x.reminders[k].minute = v; })} fmt={(v) => String(v).padStart(2, '0')} />
        </>
      )}
    </Card>
  );

  return (
    <Screen>
      <ScrollView contentContainerStyle={s.container}>
        <Title icon="bell">المنبهات</Title>
        <Text style={s.note}>كل التذكيرات تعمل بدون إنترنت وتُجدول على الجهاز مباشرة.</Text>

        <Section icon="sparkles">الصلاة على النبي ﷺ</Section>
        <Card>
          <ToggleRow label="تذكير بالصلاة على النبي" icon="sparkles" sub="إشعار متكرر خلال اليوم" value={r.salawat.on} onChange={(v) => commit((x) => { x.reminders.salawat.on = v; })} />
          {r.salawat.on && (
            <>
              <Stepper label="كل (دقيقة)" value={r.salawat.everyMin} min={15} max={360} step={15} onChange={(v) => commit((x) => { x.reminders.salawat.everyMin = v; })} />
              <Stepper label="من الساعة" value={r.salawat.from} min={0} max={23} onChange={(v) => commit((x) => { x.reminders.salawat.from = v; })} fmt={(v) => fmtHM(v, 0)} />
              <Stepper label="إلى الساعة" value={r.salawat.to} min={0} max={23} onChange={(v) => commit((x) => { x.reminders.salawat.to = v; })} fmt={(v) => fmtHM(v, 0)} />
            </>
          )}
        </Card>
        <Card>
          <ToggleRow label="تذكير بالاستغفار والذكر" icon="heart" sub="جمل قصيرة تتجدد كل مرة" value={r.istighfar.on} onChange={(v) => commit((x) => { x.reminders.istighfar.on = v; })} />
          {r.istighfar.on && <Stepper label="كل (دقيقة)" value={r.istighfar.everyMin} min={30} max={480} step={30} onChange={(v) => commit((x) => { x.reminders.istighfar.everyMin = v; })} />}
        </Card>

        <Section icon="book">الأذكار والقرآن</Section>
        {timed('morning', 'sunrise', 'أذكار الصباح', 'كل يوم')}
        {timed('evening', 'sunset', 'أذكار المساء', 'كل يوم')}
        {timed('sleep', 'moon', 'أذكار النوم', 'كل يوم')}
        {timed('khatma', 'book', 'الورد اليومي من القرآن', 'كل يوم')}
        {timed('kahf', 'mosque', 'سورة الكهف', 'كل يوم جمعة')}

        <Section icon="leaf">السنن</Section>
        <Card>
          <ToggleRow label="صيام الاثنين والخميس" icon="leaf" sub="تذكير مساء الأحد والأربعاء" value={r.sunnahFast.on} onChange={(v) => commit((x) => { x.reminders.sunnahFast.on = v; })} />
        </Card>
      </ScrollView>
    </Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { padding: 20, paddingTop: 56, paddingBottom: 130 },
  note: { color: colors.muted, textAlign: 'right', marginBottom: 6 },
}));
