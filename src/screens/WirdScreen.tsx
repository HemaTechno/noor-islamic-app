import React, { useEffect, useState } from 'react';
import { View, Text, TextInput, TouchableOpacity, ScrollView, StyleSheet, ActivityIndicator } from 'react-native';
import * as Haptics from 'expo-haptics';
import * as Clipboard from 'expo-clipboard';
import { Screen, Glass } from '../components/Glass';
import { Title, useTopPad } from '../components/ui';
import { colors, lazyStyles } from '../theme';
import { Icon } from '../components/Icon';
import { TideBar } from '../components/motion';
import { Wird, Group, loadWird, saveWird, addPages, todayKey, createGroup, joinGroup, fetchGroup, markRead, leaveGroup, flushPending, normalizeCode, setGroupLimit, markUnread, previewGroup, sharePerMember, goalLabel, goalPages, WardGoal, GroupPreview } from '../wird';

export default function WirdScreen() {
  const topPad = useTopPad();
  const [w, setW] = useState<Wird | null>(null);
  const [group, setGroup] = useState<Group | null>(null);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [gName, setGName] = useState('ورد العيلة');
  const [me, setMe] = useState('أنا');
  const [code, setCode] = useState('');
  const [gType, setGType] = useState<'khatma' | 'juz' | 'pages'>('khatma');
  const [gAmount, setGAmount] = useState(1);
  const [gDays, setGDays] = useState(30);
  const [preview, setPreview] = useState<GroupPreview | null>(null);

  useEffect(() => {
    loadWird().then(setW);
  }, []);

  useEffect(() => {
    // Before joining: show the goal and the daily share for the code that was typed, so nobody is surprised by a number.
    const c = normalizeCode(code);
    if (!/^BSR\d{3,6}$/.test(c)) { setPreview(null); return; }
    let live = true;
    const t = setTimeout(() => { previewGroup(c).then((p) => { if (live) setPreview(p); }).catch(() => { if (live) setPreview(null); }); }, 400);
    return () => { live = false; clearTimeout(t); };
  }, [code]);

  useEffect(() => {
    // after a restore the group comes back without its token: nothing to sync until the
    // person taps "ادخل تاني بالكود"
    if (!w?.group?.memberId) return;
    sync(w.group.code);
  }, [w?.group?.code, w?.group?.memberId]);

  const sync = async (c: string) => {
    if (!w?.group) return;
    try {
      const pushed = await flushPending(w);
      if (pushed !== w) setW(pushed);
      const g = await fetchGroup(c, w.group.memberId);
      setGroup(g);
      setErr('');
      if (w?.group) {
        // the share for today is frozen by the server; keep it per day so the personal streak
        // is judged against what was asked of him that day, not against a later number
        const goals = g.goal && g.share != null ? { ...(pushed.goals || {}), [todayKey()]: g.share } : pushed.goals;
        const next = await saveWird({ ...pushed, goals, group: { ...w.group, lastSync: Date.now() } });
        setW(next);
      }
    } catch {
      setErr('مفيش نت دلوقتي، هيتزامن أول ما يرجع');
    }
  };

  if (!w) {
    return (
      <Screen>
        <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center' }}>
          <ActivityIndicator color={colors.gold} />
        </View>
      </Screen>
    );
  }

  const needsRejoin = !!w.group && !w.group.memberId;
  const inGoal = !!group?.goal && group.share != null;
  const target = inGoal ? (group!.goalMet ? 0 : group!.share!) : w.target;
  const done = w.days[todayKey()] || 0;
  const pct = target <= 0 ? 100 : Math.min(100, Math.round((done / Math.max(1, target)) * 100));
  const finished = target <= 0 || done >= target;
  const myTurn = group?.turn?.id && w.group?.memberId === group.turn.id;

  const bump = async (n: number) => {
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
    const wasFinished = finished && done > 0;
    const next = await addPages(w, n);
    setW(next);
    const pagesNow = next.days[todayKey()] || 0;
    if (pagesNow >= target && target > 0 && w.group?.memberId) {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
      try {
        const g = await markRead(w.group.code, w.group.memberId);
        setGroup(g);
      } catch {
        const queued = await saveWird({ ...next, pending: [...(next.pending || []), todayKey()] });
        setW(queued);
      }
    } else if (wasFinished && pagesNow < target && w.group?.memberId) {
      // Undo: it goes back to not done. The server recalculates both streaks and the group is told if one broke.
      try {
        const g = await markUnread(w.group.code, w.group.memberId);
        setGroup(g);
      } catch {
        setErr('مش عارف أبلّغ المجموعة بالتراجع، اتأكد من النت وجرّب تاني');
      }
    }
  };

  const goalDraft: WardGoal = { type: gType, amount: gType === 'khatma' ? 1 : gAmount, days: gDays };
  const doCreate = async () => {
    setBusy(true);
    setErr('');
    try {
      const r = await createGroup(gName.trim() || 'ورد', me.trim() || 'أنا', goalDraft);
      const next = await saveWird({ ...w, group: { code: r.code, memberId: r.memberId, name: gName.trim(), lastSync: Date.now() } });
      setW(next);
      setGroup(r.group);
    } catch {
      setErr('مش عارف أعمل المجموعة، اتأكد من النت');
    }
    setBusy(false);
  };

  const doJoin = async (override?: string) => {
    const c = normalizeCode(override || code);
    if (c.length < 4) { setErr('اكتب كود المجموعة'); return; }
    setBusy(true);
    setErr('');
    try {
      const r = await joinGroup(c, me.trim() || 'أنا');
      const next = await saveWird({ ...w, group: { code: r.code, memberId: r.memberId, name: r.group.name, lastSync: Date.now() } });
      setW(next);
      setGroup(r.group);
      setCode('');
    } catch (e: any) {
      const m = e?.message;
      setErr(m === 'not_found' ? 'الكود غلط' : m === 'group_full' ? 'المجموعة كاملة' : 'مش عارف أدخل المجموعة');
    }
    setBusy(false);
  };

  const changeLimit = async (delta: number) => {
    if (!w.group || !group) return;
    const lo = group.limitRange?.min ?? 5;
    const hi = group.limitRange?.max ?? 25;
    const next = Math.max(lo, Math.min(hi, (group.maxMembers || 10) + delta));
    if (next === group.maxMembers) return;
    setGroup({ ...group, maxMembers: next });
    try {
      const g = await setGroupLimit(w.group.code, w.group.memberId, next);
      setGroup(g);
    } catch {
      setErr('مش عارف أعدّل الحد، اتأكد من النت');
    }
  };

  const doLeave = async () => {
    if (!w.group) return;
    try {
      await leaveGroup(w.group.code, w.group.memberId);
    } catch {}
    const next = await saveWird({ ...w, group: null });
    setW(next);
    setGroup(null);
  };

  return (
    <Screen>
      <ScrollView contentContainerStyle={[s.container, { paddingTop: topPad, paddingBottom: 140 }]}>
        <Title icon="flame">الورد اليومي</Title>

        {/* today */}
        <Glass style={s.today}>
          <View style={s.row}>
            <Text style={s.todayNum}>{done} / {target}</Text>
            <Text style={s.todayLbl}>صفحات النهاردة</Text>
          </View>
          <View style={s.track}>
            <TideBar progress={pct / 100} height={8} color={finished ? colors.primary : colors.gold} trackColor="transparent" />
          </View>
          <View style={s.btns}>
            <TouchableOpacity style={s.chip} onPress={() => bump(1)}><Text style={s.chipTxt}>+١</Text></TouchableOpacity>
            <TouchableOpacity style={s.chip} onPress={() => bump(2)}><Text style={s.chipTxt}>+٢</Text></TouchableOpacity>
            <TouchableOpacity style={s.chip} onPress={() => bump(5)}><Text style={s.chipTxt}>+٥</Text></TouchableOpacity>
            <TouchableOpacity style={[s.chip, s.chipGhost]} onPress={() => bump(-1)}><Text style={s.chipTxt}>تراجع</Text></TouchableOpacity>
          </View>
          {finished && (
            <View style={s.doneRow}>
              <Icon name="checkCircle" size={16} color={colors.primary} />
              <Text style={s.doneTxt}>{group?.goalMet ? 'الهدف خلص، مفيش صفحات مطلوبة تاني' : 'ورد النهاردة خلص'}</Text>
            </View>
          )}
        </Glass>

        {/* streak */}
        <Glass style={s.streak}>
          <View style={s.row}>
            <View style={s.streakItem}>
              <Text style={s.streakNum}>{w.streak}</Text>
              <Text style={s.streakLbl}>يوم متواصل</Text>
            </View>
            <View style={s.streakDiv} />
            <View style={s.streakItem}>
              <Text style={s.streakNum}>{w.best}</Text>
              <Text style={s.streakLbl}>أطول مدة</Text>
            </View>
          </View>
        </Glass>

        {/* group */}
        <Text style={s.section}>الورد مع الأصحاب</Text>
        {err ? <Text style={s.err}>{err}</Text> : null}

        {!w.group && (
          <>
            <Glass style={s.card}>
              <Text style={s.cardTitle}>اعمل مجموعة</Text>
              <TextInput value={gName} onChangeText={setGName} placeholder="اسم المجموعة" placeholderTextColor={colors.muted} style={s.input} textAlign="right" />
              <TextInput value={me} onChangeText={setMe} placeholder="اسمك" placeholderTextColor={colors.muted} style={s.input} textAlign="right" />
              <Text style={s.hint}>هدف المجموعة</Text>
              <View style={s.btns}>
                {([['khatma', 'ختمة'], ['juz', 'أجزاء'], ['pages', 'صفحات']] as const).map(([k, l]) => (
                  <TouchableOpacity key={k} style={[s.chip, gType !== k && s.chipGhost]} onPress={() => { setGType(k); setGAmount(k === 'juz' ? 5 : k === 'pages' ? 20 : 1); }}>
                    <Text style={s.chipTxt}>{l}</Text>
                  </TouchableOpacity>
                ))}
              </View>
              {gType !== 'khatma' && (
                <View style={s.limitRow}>
                  <Text style={s.limitLbl}>{gType === 'juz' ? 'عدد الأجزاء' : 'عدد الصفحات'}</Text>
                  <View style={s.stepper}>
                    <TouchableOpacity onPress={() => setGAmount(Math.max(1, gAmount - (gType === 'pages' ? 5 : 1)))} style={s.stepBtn}><Text style={s.stepTxt}>−</Text></TouchableOpacity>
                    <Text style={s.limitVal}>{gAmount.toLocaleString('ar-EG')}</Text>
                    <TouchableOpacity onPress={() => setGAmount(Math.min(gType === 'juz' ? 30 : 604, gAmount + (gType === 'pages' ? 5 : 1)))} style={s.stepBtn}><Text style={s.stepTxt}>+</Text></TouchableOpacity>
                  </View>
                </View>
              )}
              <View style={s.limitRow}>
                <Text style={s.limitLbl}>في كام يوم</Text>
                <View style={s.stepper}>
                  <TouchableOpacity onPress={() => setGDays(Math.max(1, gDays - (gDays > 14 ? 5 : 1)))} style={s.stepBtn}><Text style={s.stepTxt}>−</Text></TouchableOpacity>
                  <Text style={s.limitVal}>{gDays.toLocaleString('ar-EG')}</Text>
                  <TouchableOpacity onPress={() => setGDays(Math.min(365, gDays + (gDays >= 14 ? 5 : 1)))} style={s.stepBtn}><Text style={s.stepTxt}>+</Text></TouchableOpacity>
                </View>
              </View>
              <Text style={s.hint}>
                {goalLabel(goalDraft)}. لو انتوا واحد، نصيبك {sharePerMember(goalDraft, 1).toLocaleString('ar-EG')} صفحة في اليوم، ويتقسّم على الأعضاء كل ما حد يدخل.
              </Text>
              <TouchableOpacity style={s.primaryBtn} onPress={doCreate} disabled={busy}>
                <Text style={s.primaryTxt}>{busy ? '...' : 'اعمل المجموعة'}</Text>
              </TouchableOpacity>
            </Glass>
            <Glass style={s.card}>
              <Text style={s.cardTitle}>ادخل بكود</Text>
              <TextInput value={code} onChangeText={setCode} placeholder="كود المجموعة (BSR123)" placeholderTextColor={colors.muted} style={s.input} textAlign="right" autoCapitalize="characters" />
              {preview && (
                <View style={{ marginTop: 10 }}>
                  <Text style={s.cardTitle}>{preview.name}</Text>
                  <Text style={s.hint}>
                    {preview.goal ? goalLabel(preview.goal) + '. ' : ''}
                    نصيبك النهاردة {preview.share.toLocaleString('ar-EG')} صفحة
                    {preview.goal && preview.shareIfYouJoin !== preview.share ? `، ومن بكرة تقريبًا ${preview.shareIfYouJoin.toLocaleString('ar-EG')} لما تدخل.` : '.'}
                  </Text>
                </View>
              )}
              <TouchableOpacity style={[s.primaryBtn, s.ghostBtn]} onPress={() => doJoin()} disabled={busy}>
                <Text style={s.primaryTxt}>ادخل</Text>
              </TouchableOpacity>
            </Glass>
          </>
        )}

        {w.group && needsRejoin && (
          <Glass style={s.card}>
            <View style={s.row}>
              <Text style={s.cardTitle}>{w.group.name || 'المجموعة'}</Text>
              <Text style={s.code}>{w.group.code}</Text>
            </View>
            <Text style={s.hint}>العضوية محتاجة لمسة واحدة بس. وردك وسلسلتك وسلسلة المجموعة محفوظين على السيرفر ومش ضايعين.</Text>
            <TouchableOpacity style={s.primaryBtn} onPress={() => doJoin(w.group!.code)} disabled={busy}>
              <Text style={s.primaryTxt}>{busy ? '...' : 'ادخل تاني بالكود'}</Text>
            </TouchableOpacity>
          </Glass>
        )}

        {w.group && !needsRejoin && (
          <Glass style={s.card}>
            <View style={s.row}>
              <Text style={s.cardTitle}>كود المجموعة</Text>
              <Text style={s.code}>{w.group.code}</Text>
              <TouchableOpacity onPress={() => { Clipboard.setStringAsync(w.group!.code); Haptics.selectionAsync(); }} style={s.copyBtn} activeOpacity={0.7}>
                <Icon name="copy" size={15} color={colors.gold} />
              </TouchableOpacity>
            </View>
            <Text style={s.hint}>ابعت الكود ده لأصحابك يدخلوا بيه</Text>
            {!!group?.goal && (
              <View style={{ marginTop: 8 }}>
                <Text style={s.hint}>{goalLabel(group.goal)}</Text>
                <Text style={s.hint}>
                  {group.goalMet ? 'الهدف خلص' : `نصيبك النهاردة ${(group.share || 0).toLocaleString('ar-EG')} صفحة. ${group.shareNote || ''}`}
                </Text>
                {group.shareFrom != null && !group.goalMet && (
                  <Text style={[s.hint, { color: colors.gold }]}>
                    النصيب اتغيّر النهاردة من {group.shareFrom.toLocaleString('ar-EG')} لـ {(group.share || 0).toLocaleString('ar-EG')} صفحة عشان عدد الأعضاء اتغيّر.
                  </Text>
                )}
                {group.membersChangedToday && !group.goalMet && (
                  <Text style={s.hint}>عدد الأعضاء اتغيّر النهاردة، فالنصيب هيتعدّل من بكرة. نصيب النهاردة زي ما هو.</Text>
                )}
                <Text style={s.hint}>
                  المجموعة قرت {(group.progress || 0).toLocaleString('ar-EG')} من {goalPages(group.goal).toLocaleString('ar-EG')} صفحة
                  {group.daysLeft != null && !group.goalMet ? `، فاضل ${group.daysLeft.toLocaleString('ar-EG')} يوم` : ''}
                </Text>
                {group.goalMet && (
                  <Text style={s.turnMe}>
                    {(group.events || []).some((e) => e.type === 'goal_met' && e.early) ? 'خلصتوا قبل الميعاد. مفيش صفحات هتتوزع تاني.' : 'خلصتوا الهدف. مفيش صفحات هتتوزع تاني.'}
                  </Text>
                )}
              </View>
            )}
            {(group?.events || []).filter((e) => e.type === 'streak_broke' && e.date === group?.today).map((e, i) => (
              <Text key={i} style={[s.hint, { color: '#E2765E' }]}>
                سلسلة المجموعة اتقطعت: {e.by} رجّع ورد النهاردة، وكانت {(e.from || 0).toLocaleString('ar-EG')} يوم.
              </Text>
            ))}
            {!!group?.streak && (
              <View style={s.gStreak}>
                <Icon name="flame" size={13} color={colors.gold} />
                <Text style={s.gStreakTxt}>المجموعة متواصلة {group.streak.toLocaleString('ar-EG')} يوم</Text>
              </View>
            )}
            {group?.isOwner && group.ownerCanChange !== false && (
              <View style={s.limitRow}>
                <Text style={s.limitLbl}>حد الأعضاء</Text>
                <View style={s.stepper}>
                  <TouchableOpacity onPress={() => changeLimit(-1)} style={s.stepBtn} activeOpacity={0.7}><Text style={s.stepTxt}>−</Text></TouchableOpacity>
                  <Text style={s.limitVal}>{(group.maxMembers || 10).toLocaleString('ar-EG')}</Text>
                  <TouchableOpacity onPress={() => changeLimit(1)} style={s.stepBtn} activeOpacity={0.7}><Text style={s.stepTxt}>+</Text></TouchableOpacity>
                </View>
              </View>
            )}
            {myTurn && <Text style={s.turnMe}>الدور النهاردة عليك</Text>}
            {group?.turn && !myTurn && <Text style={s.hint}>الدور النهاردة على {group.turn.name}</Text>}
            {!group && <ActivityIndicator color={colors.gold} style={{ marginTop: 10 }} />}
            {group?.members.map((m) => (
              <View key={m.id} style={s.member}>
                <View style={s.memberLeft}>
                  {m.readToday ? <Icon name="checkCircle" size={16} color={colors.primary} /> : <Icon name="clock" size={16} color={colors.muted} />}
                  <Text style={s.memberStreak}>{m.streak}</Text>
                </View>
                <Text style={s.memberName}>{m.name}{m.id === w.group?.memberId ? ' (أنت)' : ''}</Text>
              </View>
            ))}
            <View style={s.btns}>
              <TouchableOpacity style={s.chip} onPress={() => sync(w.group!.code)}><Text style={s.chipTxt}>تحديث</Text></TouchableOpacity>
              <TouchableOpacity style={[s.chip, s.chipGhost]} onPress={doLeave}><Text style={s.chipTxt}>اخرج</Text></TouchableOpacity>
            </View>
          </Glass>
        )}
      </ScrollView>
    </Screen>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  container: { padding: 16, paddingBottom: 140 },
  today: { padding: 16, marginBottom: 12 },
  row: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between' },
  todayNum: { color: colors.text, fontSize: 26, fontWeight: '700' },
  todayLbl: { color: colors.muted, fontSize: 13 },
  track: { height: 8, borderRadius: 4, backgroundColor: colors.glassBorder, marginTop: 12, overflow: 'hidden' },
  fill: { height: 8, borderRadius: 4 },
  btns: { flexDirection: 'row-reverse', gap: 8, marginTop: 14, flexWrap: 'wrap' },
  chip: { paddingHorizontal: 16, paddingVertical: 8, borderRadius: 12, backgroundColor: colors.gold + '22', borderWidth: 1, borderColor: colors.gold + '66' },
  chipGhost: { backgroundColor: 'transparent', borderColor: colors.glassBorder },
  chipTxt: { color: colors.text, fontSize: 14 },
  doneRow: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6, marginTop: 12 },
  doneTxt: { color: colors.primary, fontSize: 13 },
  streak: { padding: 14, marginBottom: 18 },
  streakItem: { flex: 1, alignItems: 'center' },
  streakNum: { color: colors.gold, fontSize: 24, fontWeight: '700' },
  streakLbl: { color: colors.muted, fontSize: 12, marginTop: 2 },
  streakDiv: { width: 1, height: 34, backgroundColor: colors.glassBorder },
  section: { color: colors.text, fontSize: 17, textAlign: 'right', marginBottom: 10, fontWeight: '600' },
  card: { padding: 14, marginBottom: 12 },
  cardTitle: { color: colors.text, fontSize: 15, textAlign: 'right' },
  input: { backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, borderRadius: 12, paddingHorizontal: 12, height: 44, color: colors.text, fontSize: 14, marginTop: 10 },
  primaryBtn: { marginTop: 12, backgroundColor: colors.primary + '33', borderWidth: 1, borderColor: colors.primary + '88', borderRadius: 12, height: 44, alignItems: 'center', justifyContent: 'center' },
  ghostBtn: { backgroundColor: colors.gold + '22', borderColor: colors.gold + '66' },
  primaryTxt: { color: colors.text, fontSize: 15, fontWeight: '600' },
  code: { color: colors.gold, fontSize: 22, fontWeight: '700', letterSpacing: 4 },
  copyBtn: { width: 34, height: 34, borderRadius: 17, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder },
  gStreak: { flexDirection: 'row-reverse', alignItems: 'center', gap: 6, marginTop: 8 },
  gStreakTxt: { color: colors.gold, fontSize: 12.5 },
  limitRow: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', marginTop: 10 },
  limitLbl: { color: colors.muted, fontSize: 12.5 },
  stepper: { flexDirection: 'row-reverse', alignItems: 'center', gap: 12, backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, borderRadius: 14, paddingHorizontal: 10, paddingVertical: 4 },
  stepBtn: { width: 26, height: 26, alignItems: 'center', justifyContent: 'center' },
  stepTxt: { color: colors.gold, fontSize: 18, fontWeight: '700' },
  limitVal: { color: colors.text, fontSize: 14, fontWeight: '600', minWidth: 22, textAlign: 'center' },
  hint: { color: colors.muted, fontSize: 12, textAlign: 'right', marginTop: 6 },
  turnMe: { color: colors.primary, fontSize: 14, textAlign: 'right', marginTop: 8, fontWeight: '600' },
  member: { flexDirection: 'row-reverse', alignItems: 'center', justifyContent: 'space-between', paddingVertical: 10, borderTopWidth: 1, borderTopColor: colors.glassBorder, marginTop: 10 },
  memberLeft: { flexDirection: 'row-reverse', alignItems: 'center', gap: 8 },
  memberName: { color: colors.text, fontSize: 15 },
  memberStreak: { color: colors.gold, fontSize: 13 },
  err: { color: '#FF8A80', fontSize: 12, textAlign: 'right', marginBottom: 8 },
}));
