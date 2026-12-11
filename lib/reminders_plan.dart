import 'dart:convert';

import 'package:flutter/services.dart';

import 'settings.dart';

/// تذكيرات الأذكار المتكررة: الشاشة كانت بتحفظ المفاتيح ومفيش أي حاجة بتقراها، فكل
/// التذكيرات كانت ميتة. الخطة بتتبني من الإعدادات وبتتبعت للجانب الأصلي مرة واحدة،
/// وهو اللي بيجدولها بمنبهات دقيقة بتعيد تسليح نفسها.
const _reminders = MethodChannel('com.hematechno.baseera/reminders');

/// آخر خطة اتبعتت — الشاشة بتقراها عشان تقول «متسلّح» بصدق.
List<Map<String, Object>> lastReminderPlan = const [];

/// أسماء التذكيرات اللي بتظهر للمستخدم، عشان الشاشة تكتب اللي متسلّح فعلًا.
const reminderLabels = <String, String>{
  'salawat': 'الصلاة على النبي',
  'istighfar': 'الاستغفار',
  'morning': 'أذكار الصباح',
  'evening': 'أذكار المساء',
  'sleep': 'أذكار النوم',
  'kahf': 'سورة الكهف',
  'khatma': 'الختمة',
  'wird': 'الورد اليومي',
};

/// خطة التذكيرات من الإعدادات الحالية. الفارغ يعني مفيش حاجة متسلّحة.
List<Map<String, Object>> buildReminderPlan([Settings? s]) {
  final st = s ?? SettingsStore.current;
  final r = st.reminders;
  final out = <Map<String, Object>>[];

  if (r.salawat.on) {
    out.add({
      'id': 'salawat',
      'text': 'صلِّ على محمد ﷺ',
      'everyMin': r.salawat.everyMin,
      'atMinute': -1,
      'fromHour': r.salawat.from,
      'toHour': r.salawat.to,
      'sound': '',
      'loud': false,
    });
  }
  if (r.istighfar.on) {
    out.add({
      'id': 'istighfar',
      'text': 'استغفر الله',
      'everyMin': r.istighfar.everyMin,
      'atMinute': -1,
      'fromHour': 0,
      'toHour': 23,
      'sound': '',
      'loud': false,
    });
  }

  void clock(String id, bool on, int hour, int minute, String text) {
    if (!on) return;
    out.add({
      'id': id,
      'text': text,
      'everyMin': 1440,
      'atMinute': hour * 60 + minute,
      'fromHour': 0,
      'toHour': 23,
      'sound': '',
      'loud': false,
    });
  }

  clock('morning', r.morning.on, r.morning.hour, r.morning.minute, 'أذكار الصباح');
  clock('evening', r.evening.on, r.evening.hour, r.evening.minute, 'أذكار المساء');
  clock('sleep', r.sleep.on, r.sleep.hour, r.sleep.minute, 'أذكار النوم');
  clock('kahf', r.kahf.on, r.kahf.hour, r.kahf.minute, 'وقت سورة الكهف');
  clock('khatma', r.khatma.on, r.khatma.hour, r.khatma.minute, 'ورد الختمة');
  clock('wird', r.wird.on, r.wird.hour, r.wird.minute, 'الورد اليومي');

  // الذكر الصوتي: كل ذكر ليه مقطعه في assets/sounds/dhikr_*.mp3 وفاصل خاص بيه.
  for (final d in st.dhikrAudio) {
    if (!d.on) continue;
    final clip = dhikrClips.firstWhere((c) => c['id'] == d.id, orElse: () => const {});
    final text = clip['text'] ?? d.id;
    out.add({
      'id': 'dhikr_${d.id}',
      'text': text,
      'everyMin': d.everyMin,
      'atMinute': -1,
      'fromHour': 0,
      'toHour': 23,
      'sound': clip['clip'] ?? '',
      'loud': d.loud,
    });
  }
  return out;
}

/// بتبعت الخطة للنظام. بترجع عدد التذكيرات اللي اتسلّحت.
Future<int> armReminders([Settings? s]) async {
  final plan = buildReminderPlan(s);
  lastReminderPlan = plan;
  try {
    await _reminders.invokeMethod('plan', {'plan': jsonEncode(plan)});
  } catch (_) {}
  return plan.length;
}

/// بعد ريستارت المنبهات بتضيع؛ التطبيق بينادي دي كل مرة يفتح.
Future<void> rearmReminders() async {
  try {
    await _reminders.invokeMethod('rearm');
  } catch (_) {}
}
