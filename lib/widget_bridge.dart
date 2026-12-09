import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer.dart';

/// The home-screen widgets are native RemoteViews: they cannot run Dart, so the app keeps one
/// JSON blob in shared preferences (key `widget-v1`) and asks the launcher to redraw after it
/// changes. The Kotlin side reads the same key.
const widgetChannel = MethodChannel('com.hematechno.baseera/widget');

String? _last;

Future<void> pushWidgetData({
  required PrayerDay today,
  required NextPrayer next,
  required String hijri,
  String city = '',
  int? wirdDone,
  int? wirdTarget,
}) async {
  try {
    final mins = next.time.difference(DateTime.now()).inMinutes;
    final payload = <String, Object?>{
      'hijri': hijri,
      'city': city,
      'next': next.key,
      'nextTime': fmtTime(next.time),
      'nextIn': mins < 0 ? 0 : mins,
      'times': {
        for (final k in fardKeys) k: fmtTime(today[k]),
      },
      if (wirdTarget != null && wirdTarget > 0) 'wird': '${wirdDone ?? 0} / $wirdTarget',
      'at': DateTime.now().millisecondsSinceEpoch,
    };
    final json = jsonEncode(payload);
    if (json == _last) return;
    _last = json;
    final p = await SharedPreferences.getInstance();
    await p.setString('widget-v1', json);
    await widgetChannel.invokeMethod<void>('refresh');
  } catch (_) {
    // a widget that cannot refresh must never break the prayer screen
  }
}

/// Asks the launcher to offer one of the widgets on the home screen.
Future<bool> pinWidget(String provider) async {
  try {
    final ok = await widgetChannel.invokeMethod<bool>('pin', {'provider': provider});
    return ok ?? false;
  } catch (_) {
    return false;
  }
}
