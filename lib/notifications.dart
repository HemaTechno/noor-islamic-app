import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'prayer.dart';
import 'theme.dart';
import 'store.dart';

/// Adhan notifications, scheduled at the exact minute, offline, rescheduled on every open
/// and after a reboot by the plugin's boot receiver.
class Notify {
  static final FlutterLocalNotificationsPlugin _p = FlutterLocalNotificationsPlugin();
  static bool ready = false;

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('tz: $e');
    }
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _p.initialize(settings: const InitializationSettings(android: android));
    ready = true;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> askPermission() async {
    try {
      await _android?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('notif permission: $e');
    }
  }

  static Future<void> askExact() async {
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('exact permission: $e');
    }
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'adhan',
      'الأذان',
      channelDescription: 'تنبيه بوقت كل صلاة',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
    ),
  );

  /// Wipes and rebuilds the next [days] days. Cheap: a few dozen local alarms.
  static Future<void> reschedule(Settings s, double lat, double lon, {int days = 7}) async {
    if (!ready) return;
    try {
      await _p.cancelAll();
    } catch (e) {
      debugPrint('cancel: $e');
    }
    final now = DateTime.now();
    for (var i = 0; i < days; i++) {
      final date = now.add(Duration(days: i));
      PrayerDay day;
      try {
        day = computeDay(lat, lon, date, s);
      } catch (e) {
        debugPrint('compute: $e');
        continue;
      }
      for (var j = 0; j < prayerKeys.length; j++) {
        final k = prayerKeys[j];
        if (k == 'sunrise') continue;
        if (!(s.alert[k] ?? true) || !s.alertsOn) continue;
        final at = day[k];
        if (!at.isAfter(now)) continue;
        final id = i * 10 + j;
        try {
          await _p.zonedSchedule(
            id: id,
            title: 'صلاة ${prayerNames[k]}',
            body: 'حان الآن وقت صلاة ${prayerNames[k]}',
            scheduledDate: tz.TZDateTime.from(at, tz.local),
            notificationDetails: _details,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          );
          if (s.preMin > 0) {
            final before = at.subtract(Duration(minutes: s.preMin));
            if (before.isAfter(now)) {
              await _p.zonedSchedule(
                id: 500 + id,
                title: 'قبل صلاة ${prayerNames[k]}',
                body: 'فاضل ${ar('${s.preMin}')} دقيقة على صلاة ${prayerNames[k]}',
                scheduledDate: tz.TZDateTime.from(before, tz.local),
                notificationDetails: _details,
                androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
              );
            }
          }
        } catch (e) {
          debugPrint('schedule $k: $e');
        }
      }
    }
  }
}
