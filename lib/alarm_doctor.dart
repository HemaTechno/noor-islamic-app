import 'dart:convert';

import 'package:flutter/services.dart';

/// What the phone actually allows, read back from the Android side.
///
/// The adhan used to fail with nothing to look at. Every answer here comes from the system
/// itself (AlarmManager, NotificationManager, PowerManager), not from what the app meant to do.
const _alarms = MethodChannel('com.hematechno.baseera/alarms');

/// Set by the render tests so a screenshot can show the state a real phone would be in.
Map<String, Object?>? alarmTestState;

class AlarmInfo {
  final bool exact;
  final bool battery;
  final bool notif;
  final bool fullScreen;
  final int sdk;
  final String brand;
  final DateTime? nextSystemAlarm;

  /// The next iqama the phone holds, and how often the dhikr pill is set to come back.
  final DateTime? iqamaNext;
  final int islandEveryMin;

  /// The alarms the app put in the system, newest arm first.
  final List<AlarmEntry> armed;

  /// The last adhan that actually fired, and whether the app was up.
  final FireRecord? last;

  const AlarmInfo({
    required this.exact,
    required this.battery,
    required this.notif,
    required this.fullScreen,
    required this.sdk,
    required this.brand,
    required this.armed,
    required this.nextSystemAlarm,
    required this.iqamaNext,
    required this.islandEveryMin,
    required this.last,
  });

  bool get allGood => exact && battery && notif;
}

class AlarmEntry {
  final DateTime at;
  final String key;
  final String mode;
  const AlarmEntry(this.at, this.key, this.mode);
}

class FireRecord {
  final DateTime at;
  final String prayer;

  /// foreground, background or killed: the line that says which case the phone allowed.
  final String state;
  const FireRecord(this.at, this.prayer, this.state);
}

class AlarmDoctor {
  static Future<AlarmInfo> state() async {
    final fake = alarmTestState;
    final raw = fake ?? await _read();
    return _parse(raw);
  }

  static Future<Map<String, Object?>> _read() async {
    try {
      final m = await _alarms.invokeMethod<Map<Object?, Object?>>('state');
      return m?.map((k, v) => MapEntry('$k', v)) ?? <String, Object?>{};
    } catch (_) {
      return <String, Object?>{};
    }
  }

  static AlarmInfo _parse(Map<String, Object?> m) {
    List<AlarmEntry> armed = const [];
    try {
      final o = jsonDecode('${m['armed'] ?? '{}'}');
      if (o is Map) {
        final list = (o['alarms'] as List?) ?? const [];
        armed = [
          for (final e in list)
            if (e is Map && e['at'] is int)
              AlarmEntry(
                DateTime.fromMillisecondsSinceEpoch(e['at'] as int),
                '${e['key'] ?? ''}',
                '${e['mode'] ?? ''}',
              ),
        ];
      }
    } catch (_) {}
    FireRecord? last;
    try {
      final o = jsonDecode('${m['last'] ?? '{}'}');
      if (o is Map && o['at'] is int) {
        last = FireRecord(
          DateTime.fromMillisecondsSinceEpoch(o['at'] as int),
          '${o['prayer'] ?? ''}',
          '${o['state'] ?? ''}',
        );
      }
    } catch (_) {}
    final next = m['nextSystemAlarm'];
    final iq = m['iqamaNext'];
    final island = m['islandEvery'];
    return AlarmInfo(
      exact: m['exact'] == true,
      battery: m['battery'] == true,
      notif: m['notif'] == true,
      fullScreen: m['fullScreen'] == true,
      sdk: (m['sdk'] as int?) ?? 0,
      brand: '${m['brand'] ?? ''}',
      armed: armed,
      nextSystemAlarm: (next is int && next > 0)
          ? DateTime.fromMillisecondsSinceEpoch(next)
          : null,
      iqamaNext: (iq is int && iq > 0) ? DateTime.fromMillisecondsSinceEpoch(iq) : null,
      islandEveryMin: (island is int && island > 0) ? island ~/ 60000 : 0,
      last: last,
    );
  }

  static Future<void> requestExact() => _call('requestExact');
  static Future<void> requestBattery() => _call('requestBattery');
  static Future<void> requestFullScreen() => _call('requestFullScreen');
  static Future<void> requestNotifications() => _call('requestNotifications');
  static Future<void> appSettings() => _call('appSettings');
  static Future<void> rearm() => _call('rearm');

  /// «جرّب أذان بعد دقيقتين»: the same alarm, the same receiver, the same player as a prayer.
  static Future<void> test({int minutes = 2}) async {
    try {
      await _alarms.invokeMethod('test', {'minutes': minutes});
    } catch (_) {}
  }

  static Future<void> _call(String name) async {
    try {
      await _alarms.invokeMethod(name);
    } catch (_) {}
  }
}
