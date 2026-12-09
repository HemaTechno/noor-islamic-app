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
    // keep whatever the recitation side last wrote
    final old = p.getString('widget-v1');
    var merged = payload;
    if (old != null) {
      try {
        final m = jsonDecode(old);
        if (m is Map<String, dynamic> && m['quran'] != null) merged = {...payload, 'quran': m['quran']};
      } catch (_) {}
    }
    await p.setString('widget-v1', jsonEncode(merged));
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

/// The recitation widget mirrors whatever the player is doing right now.
Future<void> pushQuranNow({
  required String title,
  required String reciter,
  required bool playing,
  required double progress,
}) async {
  try {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('widget-v1');
    Map<String, dynamic> m = {};
    if (raw != null) {
      try {
        final d = jsonDecode(raw);
        if (d is Map<String, dynamic>) m = d;
      } catch (_) {}
    }
    m['quran'] = {
      'title': title,
      'reciter': reciter,
      'playing': playing,
      'progress': (progress * 100).clamp(0, 100).round(),
    };
    await p.setString('widget-v1', jsonEncode(m));
    await widgetChannel.invokeMethod<void>('refresh');
  } catch (_) {}
}
