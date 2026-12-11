import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'location.dart';
import 'prayer.dart';
import 'theme.dart';
import 'settings.dart';
import 'util.dart';
import './clock.dart';

/// Adhan notifications, scheduled at the exact minute, offline, rescheduled on every open
/// and after a reboot by the plugin's boot receiver.
/// Set by the render tests so a screenshot can show the state a real phone would be in.
bool? notifTestOk;
bool? exactTestOk;

class Notify {
  static final FlutterLocalNotificationsPlugin _p =
      FlutterLocalNotificationsPlugin();
  static bool ready = false;

  /// The last thing that went wrong, in plain words. Every notification call used to swallow
  /// its error, so a phone that refused to post one looked exactly like an app that never
  /// tried. The settings screen shows this line.
  static String lastError = '';

  static void _note(String where, Object e) {
    lastError = '$where: $e';
    debugPrint(lastError);
  }

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('tz: $e');
    }
    const android = AndroidInitializationSettings('@drawable/ic_notification');
    await _p.initialize(
      settings: const InitializationSettings(android: android),
    );
    ready = true;
  }

  /// Schedules one notification. Exact first; if the phone refuses the exact alarm, the same
  /// notification is scheduled inexactly instead of being dropped. Losing a minute beats
  /// losing the reminder.
  static Future<bool> _sched({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required NotificationDetails details,
  }) async {
    if (!ready) {
      lastError = 'الإشعارات لسه ما اتهيأتش';
      return false;
    }
    final when = tz.TZDateTime.from(at, tz.local);
    try {
      await _p.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
      return true;
    } catch (e) {
      _note('exact $id', e);
      try {
        await _p.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: when,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
        return true;
      } catch (e2) {
        _note('inexact $id', e2);
        return false;
      }
    }
  }

  /// Posts one notification right now, so the settings screen can say whether this phone
  /// lets بصيرة post at all, instead of leaving him to guess. Returns what actually happened.
  static Future<String> testNow() async {
    if (!ready) {
      lastError = 'الإشعارات ما اتهيأتش على التطبيق';
      return 'الإشعارات ما اتهيأتش على التطبيق. اقفل التطبيق وافتحه تاني.';
    }
    if (!await notificationsAllowed()) {
      await askPermission();
      if (!await notificationsAllowed()) {
        lastError = 'الإشعارات مقفولة لبصيرة في إعدادات الموبايل';
        return 'الإشعارات مقفولة لبصيرة في إعدادات الموبايل. افتحها وبعدين جرّب تاني.';
      }
    }
    try {
      await _p.show(
        id: 8801,
        title: 'بصيرة · تجربة إشعار',
        body: 'لو قريت ده، الإشعارات شغالة على الموبايل ده.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            // قناة مستقلة بأهمية عالية وصوت، عشان تبان زي إشعار حقيقي (بانر) مش سطر ساكت.
            // أهمية القناة بتتثبت أول مرة تتخلق، فالقناة القديمة الساكتة مش بتنفع للتجربة.
            'baseera_test',
            'تجربة الإشعارات',
            channelDescription: 'إشعار تجربة واحد من شاشة الإعدادات',
            importance: Importance.max,
            priority: Priority.max,
            playSound: true,
            enableVibration: true,
          ),
        ),
      );
      lastError = '';
      final held = await pendingCount();
      return 'اتبعت. لو مش ظاهر في شريط الإشعارات، يبقى الموبايل مخبّي إشعارات بصيرة '
          '(شوف «إعدادات إشعارات التطبيق»). إشعارات محفوظة عند النظام: $held';
    } catch (e) {
      _note('test', e);
      return 'مقدرتش أبعت: $lastError';
    }
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android => _p
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// How many notifications the phone is actually holding for us. A screen can say it
  /// scheduled a week of reminders; this is what the system kept.
  static Future<int> pendingCount() async {
    try {
      final list = await _p.pendingNotificationRequests();
      return list.length;
    } catch (_) {
      return 0;
    }
  }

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

  /// What Settings shows instead of guessing: can a notification be posted at all,
  /// and can it be posted at an exact minute.
  static Future<bool> notificationsAllowed() async {
    final fake = notifTestOk;
    if (fake != null) return fake;
    try {
      return await _android?.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> exactAllowed() async {
    final fake = exactTestOk;
    if (fake != null) return fake;
    try {
      return await _android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// The adhan notification is the screen and the record; the sound comes from the app's own
  /// player (see `lib/adhan_sound.dart`), which is the only way the level in the settings can
  /// mean anything. One channel per recording is no longer needed, but the id keeps the
  /// per-recording channels from old builds alive so nothing is left dangling on the phone.
  static NotificationDetails _adhanDetails(String sound) => NotificationDetails(
    android: AndroidNotificationDetails(
      'adhan_play',
      'الأذان',
      channelDescription:
          'شاشة الأذان عند دخول الوقت. الصوت من مشغل التطبيق نفسه.',
      importance: Importance.max,
      priority: Priority.high,
      playSound: false,
      enableVibration: true,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
    ),
  );

  /// The iqama is its own channel for the same reason the adhan is: the sound is locked
  /// when a channel is first created, so the silent iqama and the sounded one cannot share.
  static NotificationDetails _iqamaDetails(bool sound, bool tone) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          !sound ? 'iqama_silent' : (tone ? 'iqama_tone' : 'iqama_sound'),
          !sound ? 'الإقامة (بدون صوت)' : 'الإقامة (بصوت)',
          channelDescription: 'تنبيه دخول وقت الإقامة بعد الأذان',
          importance: sound ? Importance.max : Importance.high,
          priority: Priority.high,
          playSound: sound,
          sound: !sound
              ? null
              : RawResourceAndroidNotificationSound(
                  tone ? 'iqama_tone' : 'iqama_1',
                ),
          enableVibration: true,
          fullScreenIntent: true,
          category: AndroidNotificationCategory.alarm,
        ),
      );

  static const _reminderDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminder',
      'تنبيهات',
      channelDescription: 'تنبيه قبل الصلاة',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      category: AndroidNotificationCategory.reminder,
    ),
  );

  /// The standing notification: the next prayer, its time, and how long is left, ticking on the
  /// phone's own clock. Between the adhan and the iqama it turns into the iqama countdown, which
  /// is the number he actually watches. It was a setting with nothing behind it until now.
  static const _statusId = 800;
  static String _statusKey = '';
  static Map<String, Object?>? _statusLast;

  static AndroidNotificationDetails _statusAndroid(int whenMs) =>
      AndroidNotificationDetails(
        'status_next',
        'الصلاة القادمة',
        channelDescription:
            'إشعار ثابت فيه الصلاة القادمة والوقت الفاضل عليها وعلى الإقامة',
        importance: Importance.low,
        priority: Priority.low,
        playSound: false,
        enableVibration: false,
        ongoing: true,
        autoCancel: false,
        onlyAlertOnce: true,
        showWhen: true,
        when: whenMs,
        usesChronometer: true,
        chronometerCountDown: true,
        category: AndroidNotificationCategory.status,
        visibility: NotificationVisibility.public,
      );

  /// [mode] is 'adhan' for the wait to the next prayer, 'iqama' for the wait to its iqama.
  /// The standing card is built natively now (PrayerNotif.kt), with a real Chronometer and the
  /// app's own colours. This keeps the call sites and does nothing, so the plugin never posts a
  /// second copy of it.
  static Future<void> status({
    required bool on,
    required String mode,
    required String name,
    required String timeText,
    required DateTime at,
    int iqamaMins = 0,
  }) async {
    return;
  }

  static Future<void> _statusLegacy({
    required bool on,
    required String mode,
    required String name,
    required String timeText,
    required DateTime at,
    int iqamaMins = 0,
  }) async {
    if (!ready) return;
    try {
      if (!on) {
        if (_statusKey.isNotEmpty) {
          await _p.cancel(id: _statusId);
          _statusKey = '';
          _statusLast = null;
        }
        return;
      }
      _statusLast = {
        'mode': mode,
        'name': name,
        'timeText': timeText,
        'at': at.millisecondsSinceEpoch,
        'iqamaMins': iqamaMins,
      };
      final key =
          '$mode|$name|$timeText|${at.millisecondsSinceEpoch}|$iqamaMins';
      if (key == _statusKey) return;
      _statusKey = key;
      final title = mode == 'iqama'
          ? 'صلاة $name · الإقامة $timeText'
          : 'الصلاة القادمة: $name · $timeText';
      final body = mode == 'iqama'
          ? 'فاضل على الإقامة'
          : (iqamaMins > 0
                ? 'فاضل على الأذان · الإقامة بعد الأذان ${ar('$iqamaMins')} دقيقة'
                : 'فاضل على الأذان');
      await _p.show(
        id: _statusId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: _statusAndroid(at.millisecondsSinceEpoch),
        ),
      );
    } catch (e) {
      debugPrint('status: $e');
    }
  }

  /// Cancelling everything (a reschedule does) takes the standing notification with it: put it
  /// back from the last thing it said.
  static Future<void> restoreStatus() async {
    final m = _statusLast;
    if (m == null) return;
    _statusKey = '';
    await status(
      on: true,
      mode: '${m['mode']}',
      name: '${m['name']}',
      timeText: '${m['timeText']}',
      at: DateTime.fromMillisecondsSinceEpoch(m['at'] as int),
      iqamaMins: (m['iqamaMins'] as int?) ?? 0,
    );
  }

  /// The id of the adhan or iqama notification that opened the app, if one did.
  /// Adhan ids are day*10 + prayer index; iqama ids are 900 above those.
  static Future<int?> launchedByAlarm() async {
    try {
      final d = await _p.getNotificationAppLaunchDetails();
      if (d == null || !d.didNotificationLaunchApp) return null;
      final id = d.notificationResponse?.id;
      if (id == null) return null;
      if (id >= 900 || id < 500) return id;
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Stopping the adhan is cancelling its notification: the sound belongs to it.
  static Future<void> cancel(int id) async {
    try {
      await _p.cancel(id: id);
    } catch (_) {}
  }

  static Future<void> cancelAll() async {
    try {
      await _p.cancelAll();
    } catch (_) {}
  }

  /// Wipes and rebuilds the next [days] days. Cheap: a few dozen local alarms.
  /// The prayers he has already marked done, read where the reminder schedule needs it.
  static Future<Map<String, bool>> loadDoneMap() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString('prayer-done');
      if (raw == null) return const {};
      final j = jsonDecode(raw);
      if (j is Map) {
        return j.map((k, v) => MapEntry('$k', v == true));
      }
    } catch (_) {}
    return const {};
  }

  /// Ids for the quarter-hour nudges after a prayer. Their own range, so marking the prayer
  /// done can cancel exactly them and nothing else.
  static int _missedId(int day, int j, int k) => 2000 + day * 100 + j * 10 + k;

  /// Stops the nudges for one prayer once he marks it done.
  static Future<void> cancelMissed(int prayerIndex, {int day = 0}) async {
    if (!ready) return;
    for (var k = 0; k < 8; k++) {
      try {
        await _p.cancel(id: _missedId(day, prayerIndex, k));
      } catch (_) {}
    }
  }

  static Timer? _planTimer;

  /// Settings screens call this after any change. It waits a moment and re-plans once, so a
  /// slider drag or a run of toggles costs one pass instead of one per tap.
  static void replanSoon() {
    _planTimer?.cancel();
    _planTimer = Timer(const Duration(milliseconds: 700), () {
      replan();
    });
  }

  /// Rebuilds the whole plan from the settings as they are right now. The plan used to be
  /// built only at launch, so a reminder switched on in the evening never fired until the app
  /// was opened again.
  static Future<void> replan() async {
    try {
      await Loc.refresh();
      await reschedule(
        SettingsStore.current,
        Loc.lat,
        Loc.lon,
        done: await loadDoneMap(),
      );
    } catch (e) {
      _note('replan', e);
    }
  }

  /// The adhkar and dhikr reminders from المنبهات. They were saved, shown and never turned
  /// into a notification: the whole section did nothing on the phone.
  static Future<void> _scheduleReminders(
    Settings s,
    DateTime now,
    int days,
  ) async {
    final r = s.reminders;

    Future<void> daily(
      int base,
      ClockReminder c,
      String title,
      String body, {
      bool fridaysOnly = false,
    }) async {
      if (!c.on) return;
      for (var i = 0; i < days; i++) {
        final d = now.add(Duration(days: i));
        if (fridaysOnly && d.weekday != DateTime.friday) continue;
        final at0 = DateTime(d.year, d.month, d.day, c.hour, c.minute);
        if (!at0.isAfter(now)) continue;
        try {
          await _sched(
            id: base + i,
            title: title,
            body: body,
            at: at0,
            details: _reminderDetails,
          );
        } catch (e) {
          _note('reminder $base', e);
        }
      }
    }

    await daily(
      3000,
      r.morning,
      'أذكار الصباح',
      'وقت أذكار الصباح · حصن المسلم',
    );
    await daily(
      3020,
      r.evening,
      'أذكار المساء',
      'وقت أذكار المساء · حصن المسلم',
    );
    await daily(3040, r.sleep, 'أذكار النوم', 'اقفل يومك بأذكار النوم');
    await daily(3060, r.khatma, 'وردك من القرآن', 'لسه ما قريتش وردك النهاردة');
    await daily(
      3080,
      r.kahf,
      'سورة الكهف',
      'النهاردة جمعة · وقت سورة الكهف',
      fridaysOnly: true,
    );
    await daily(3100, r.wird, 'ورد البصيرة اليومي', 'وقت وردك اليومي');

    /// A reminder every N minutes inside the hours it is allowed to fire. Two days is enough:
    /// the app is opened long before the plan runs out, and every extra day is another hundred
    /// notifications the phone has to hold.
    Future<void> everyN(
      int base,
      int everyMin,
      int fromH,
      int toH,
      int cap,
      String title,
      String body,
    ) async {
      if (everyMin < 5) return;
      for (var i = 0; i < (days < 2 ? days : 2); i++) {
        final d = now.add(Duration(days: i));
        var k = 0;
        for (var m = fromH * 60; m <= toH * 60 && k < cap; m += everyMin) {
          final at0 = DateTime(
            d.year,
            d.month,
            d.day,
          ).add(Duration(minutes: m));
          if (!at0.isAfter(now)) continue;
          try {
            await _sched(
              id: base + i * 60 + k,
              title: title,
              body: body,
              at: at0,
              details: _reminderDetails,
            );
            k++;
          } catch (e) {
            _note('reminder $base', e);
            break;
          }
        }
      }
    }

    if (r.salawat.on) {
      await everyN(
        4000,
        r.salawat.everyMin,
        r.salawat.from,
        r.salawat.to,
        50,
        'صلي على النبي ﷺ',
        'الصلاة على النبي ﷺ · ذكر خفيف',
      );
    }
    if (r.istighfar.on) {
      await everyN(
        4500,
        r.istighfar.everyMin,
        6,
        23,
        50,
        'استغفر الله',
        'ذكر قصير في وقتك',
      );
    }

    // صيام الاثنين والخميس: the reminder lands the evening before, when the intention matters.
    if (r.sunnahFast) {
      for (var i = 0; i < days; i++) {
        final tomorrow = now.add(Duration(days: i + 1));
        if (tomorrow.weekday != DateTime.monday &&
            tomorrow.weekday != DateTime.thursday) {
          continue;
        }
        final at0 = DateTime(
          now.add(Duration(days: i)).year,
          now.add(Duration(days: i)).month,
          now.add(Duration(days: i)).day,
          21,
          0,
        );
        if (!at0.isAfter(now)) continue;
        try {
          await _sched(
            id: 5000 + i,
            title: 'صيام بكرة',
            body: 'بكرة يوم صيام سنة، لو حابب',
            at: at0,
            details: _reminderDetails,
          );
        } catch (e) {
          _note('reminder fast', e);
        }
      }
    }
  }

  static Future<void> reschedule(
    Settings s,
    double lat,
    double lon, {
    int days = 7,
    Map<String, bool> done = const {},
  }) async {
    if (!ready) return;
    try {
      await _p.cancelAll();
    } catch (e) {
      debugPrint('cancel: $e');
    }
    final now = clockNow();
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
          await _sched(
            id: id,
            title: 'صلاة ${prayerNames[k]}',
            body: 'حان الآن وقت صلاة ${prayerNames[k]}',
            at: at,
            details: _adhanDetails((s.sound[k] ?? 'default')),
          );
          // Iqama: the adhan plus the minutes set for this prayer. Nothing used to be
          // scheduled here at all, so iqama never fired.
          // The iqama card is native (PrayerNotif.kt): a live countdown with a «صليتها» action.
          // Nothing is scheduled here, so there is exactly one iqama notification.
          // A prayer that came and was not marked done: keep nudging every quarter of an hour
          // for two hours, and stop the moment he marks it. Today only.
          if (i == 0 &&
              (s.alert[k] ?? true) &&
              s.alertsOn &&
              done['${dkOf(now)}-$k'] != true) {
            for (var m = 1; m <= 8; m++) {
              final nudge = at.add(Duration(minutes: 15 * m));
              if (!nudge.isAfter(now)) continue;
              await _sched(
                id: _missedId(i, j, m - 1),
                title: 'لسه ما علّمتش صلاة ${prayerNames[k]}',
                body: 'لو صليت، علّم عليها في بصيرة وخلاص.',
                at: nudge,
                details: _reminderDetails,
              );
            }
          }
          if (s.preMin > 0) {
            final before = at.subtract(Duration(minutes: s.preMin));
            if (before.isAfter(now)) {
              await _sched(
                id: 500 + id,
                title: 'قبل صلاة ${prayerNames[k]}',
                body:
                    'فاضل ${ar('${s.preMin}')} دقيقة على صلاة ${prayerNames[k]}',
                at: before,
                details: _reminderDetails,
              );
            }
          }
        } catch (e) {
          _note('schedule $k', e);
        }
      }
    }
    try {
      await _scheduleReminders(s, now, days);
    } catch (e) {
      _note('reminders', e);
    }
    // cancelAll took the standing notification with it; it goes back on the same screen.
    await restoreStatus();
  }
}
