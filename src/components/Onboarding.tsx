import React, { useEffect, useState } from 'react';
import { View, Text, TouchableOpacity, StyleSheet, AppState, Modal } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { Icon } from './Icon';
import { showDialog } from './Dialog';
import { hasDndAccess, openDndSettings } from '../native';
import { colors, lazyStyles } from '../theme';

const KEY = 'onboard-dnd-v1';

/** First run: the adhan can only break through silent mode with this permission, so it is a required step. */
export function OnboardingGate() {
  const [need, setNeed] = useState(false);

  const check = async () => {
    try {
      if (hasDndAccess()) {
        await AsyncStorage.setItem(KEY, '1');
        setNeed(false);
        return true;
      }
      const done = await AsyncStorage.getItem(KEY);
      setNeed(!done);
      return !!done;
    } catch {
      return true;
    }
  };

  useEffect(() => {
    check();
    const sub = AppState.addEventListener('change', (v) => { if (v === 'active') check(); });
    return () => sub.remove();
  }, []);

  if (!need) return null;

  const verified = async () => {
    if (hasDndAccess()) {
      await AsyncStorage.setItem(KEY, '1');
      setNeed(false);
    } else {
      showDialog({
        title: 'السماح لسه مش مفعّل',
        body: 'افتح الإعدادات، دوّر على «بصيرة» في قائمة التطبيقات، وفعّل «عدم الإزعاج»، وبعدها ارجع واضغط تحققت.',
        icon: 'info',
        buttons: [{ text: 'حسنًا', style: 'ghost' }, { text: 'افتح الإعدادات', style: 'primary', onPress: () => openDndSettings() }],
      });
    }
  };

  return (
    <Modal visible transparent={false} animationType="fade" onRequestClose={() => {}}>
      <View style={s.root}>
        <View style={s.badge}><Icon name="bell" size={34} color={colors.gold} /></View>
        <Text style={s.title}>خطوة واحدة قبل ما نبدأ</Text>
        <Text style={s.body}>
          عشان الأذان يوصلك في ميعاده حتى لو الموبايل على الصامت، لازم تسمح لتطبيق بصيرة يتخطى وضع «عدم الإزعاج».
        </Text>
        <Text style={s.body2}>
          الإذن ده مش بيتفعّل من جوه التطبيق، بتفعّله من إعدادات الموبايل مرة واحدة بس، وبعدها الأذان هيشتغل معاك على طول.
        </Text>
        <TouchableOpacity style={s.primary} activeOpacity={0.85} onPress={() => openDndSettings()}>
          <Text style={s.primaryTxt}>افتح إعدادات عدم الإزعاج</Text>
        </TouchableOpacity>
        <TouchableOpacity style={s.ghost} activeOpacity={0.8} onPress={verified}>
          <Text style={s.ghostTxt}>تحققت، كمّل</Text>
        </TouchableOpacity>
        <Text style={s.note}>بصيرة محتاجة الإذن ده عشان الصلاة تيجي في وقتها.</Text>
      </View>
    </Modal>
  );
}

const s = lazyStyles(() => StyleSheet.create({
  root: { flex: 1, backgroundColor: colors.bgTop, alignItems: 'center', justifyContent: 'center', padding: 28 },
  badge: { width: 84, height: 84, borderRadius: 42, alignItems: 'center', justifyContent: 'center', backgroundColor: colors.glass, borderWidth: 1, borderColor: colors.glassBorder, marginBottom: 22 },
  title: { color: colors.text, fontSize: 23, fontWeight: '700', textAlign: 'center', marginBottom: 14 },
  body: { color: colors.text, fontSize: 15.5, lineHeight: 26, textAlign: 'center', writingDirection: 'rtl' },
  body2: { color: colors.muted, fontSize: 13.5, lineHeight: 23, textAlign: 'center', marginTop: 10, writingDirection: 'rtl' },
  primary: { marginTop: 30, backgroundColor: colors.gold, paddingVertical: 15, paddingHorizontal: 26, borderRadius: 18, alignSelf: 'stretch', alignItems: 'center' },
  primaryTxt: { color: colors.bgTop, fontSize: 16, fontWeight: '700' },
  ghost: { marginTop: 12, paddingVertical: 13, alignSelf: 'stretch', alignItems: 'center', borderRadius: 18, borderWidth: 1, borderColor: colors.glassBorder },
  ghostTxt: { color: colors.text, fontSize: 15 },
  note: { color: colors.muted, fontSize: 11.5, textAlign: 'center', marginTop: 20 },
}));
