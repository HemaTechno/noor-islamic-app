import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'location.dart';
import 'prayer.dart';
import 'settings.dart' hide fardKeys;
import './clock.dart';

/// The home-screen widgets are native RemoteViews: they cannot run Dart, so the app keeps one
/// JSON blob in shared preferences (key `widget-v1`) and asks the launcher to redraw after it
/// changes. The Kotlin side reads the same key.
const widgetChannel = MethodChannel('com.hematechno.baseera/widget');

String? _last;

const _gregMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

/// "٩ ديسمبر" — the same shape main prints on the card.
String gregDay(DateTime d) => '${_arNum(d.day)} ${_gregMonths[d.month - 1]}';

String _arNum(int v) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return '$v'.split('').map((c) => int.tryParse(c) == null ? c : digits[int.parse(c)]).join();
}

/// The whole style block: every widget-tab choice travels with the data so Kotlin can draw it.
Map<String, Object?> widgetStyleJson(WidgetCfg c) => {
      'bg': c.bg,
      'alpha': c.alpha,
      'radius': c.radius,
      'text': c.text,
      'accent': c.accent,
      'showCity': c.showCity,
      'showWeather': c.showWeather,
      'showHijri': c.showHijri,
      'showGreg': c.showGreg,
      'photo': c.photo,
      'photoZoom': c.photoZoom,
      'photoX': c.photoX,
      'photoY': c.photoY,
      'auto': c.auto,
      'font': c.font,
      'iconStyle': c.iconStyle,
      'iconTint': c.iconTint,
      'showIcons': c.showIcons,
      'countdown': c.countdown,
      'highlight': c.highlight,
      'prayBg': c.prayBg,
      'prayRadius': c.prayRadius,
      'markBg': c.markBg,
      'markRadius': c.markRadius,
      'showDay': c.showDay,
      'rowOn': c.rowOn,
      'cityLang': SettingsStore.current.cityLang,
    };

Future<Map<String, dynamic>> _readBlob() async {
  final p = await SharedPreferences.getInstance();
  final raw = p.getString('widget-v1');
  if (raw != null) {
    try {
      final d = jsonDecode(raw);
      if (d is Map<String, dynamic>) return d;
    } catch (_) {}
  }
  return <String, dynamic>{};
}

/// Pulls the current temperature from open-meteo (no key, no account) and keeps it for half an
/// hour. A widget must never block or crash on a bad network: every failure leaves the last value.
Future<void> refreshWidgetWeather({bool force = false}) async {
  try {
    final p = await SharedPreferences.getInstance();
    final at = p.getInt('widget-weather-at') ?? 0;
    final age = clockNow().millisecondsSinceEpoch - at;
    if (!force && age < 30 * 60 * 1000 && p.getString('widget-weather') != null) return;
    final uri = Uri.parse(
      'https://api.open-meteo.com/v1/forecast?latitude=${Loc.lat.toStringAsFixed(3)}'
      '&longitude=${Loc.lon.toStringAsFixed(3)}&current=temperature_2m,weather_code&timezone=auto',
    );
    final r = await http.get(uri).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return;
    final j = jsonDecode(r.body);
    final cur = j is Map ? j['current'] : null;
    if (cur is! Map) return;
    final t = cur['temperature_2m'];
    if (t is! num) return;
    final code = cur['weather_code'] is num ? (cur['weather_code'] as num).toInt() : 0;
    await p.setString('widget-weather', jsonEncode({'t': t.round(), 'c': code}));
    await p.setInt('widget-weather-at', clockNow().millisecondsSinceEpoch);
  } catch (_) {}
}

/// The city line's other language. We only store one name, so English gets the known pairs and
/// falls back to the stored name rather than inventing a translation.
const _cityEn = {
  'القاهرة': 'Cairo',
  'الجيزة': 'Giza',
  'الإسكندرية': 'Alexandria',
  'بنها': 'Banha',
  'بنى سويف': 'Beni Suef',
  'بني سويف': 'Beni Suef',
  'المنصورة': 'Mansoura',
  'طنطا': 'Tanta',
  'أسيوط': 'Assiut',
  'اسيوط': 'Assiut',
  'الفيوم': 'Fayoum',
  'الزقازيق': 'Zagazig',
  'دمياط': 'Damietta',
  'بورسعيد': 'Port Said',
  'السويس': 'Suez',
  'الإسماعيلية': 'Ismailia',
  'الأقصر': 'Luxor',
  'أسوان': 'Aswan',
  'الغردقة': 'Hurghada',
  'شرم الشيخ': 'Sharm El Sheikh',
  'موقعك الحالي': 'Your location',
};

/// The city name in the language chosen on the widget tab.
String cityLabel() => SettingsStore.current.cityLang == 'en' ? (_cityEn[Loc.label] ?? Loc.label) : Loc.label;

Future<void> pushWidgetData({
  required PrayerDay today,
  required NextPrayer next,
  required String hijri,
  String? city,
  int? wirdDone,
  int? wirdTarget,
}) async {
  try {
    final mins = next.time.difference(clockNow()).inMinutes;
    final cfg = SettingsStore.current.widget;
    final p = await SharedPreferences.getInstance();
    var weather = p.getString('widget-weather');
    final payload = <String, Object?>{
      'hijri': hijri,
      'greg': gregDay(clockNow()),
      'city': city ?? cityLabel(),
      'next': next.key,
      'nextTime': fmtTime(next.time),
      'nextIn': mins < 0 ? 0 : mins,
      'times': {
        for (final k in fardKeys) k: fmtTime(today[k]),
      },
      if (wirdTarget != null && wirdTarget > 0) 'wird': '${wirdDone ?? 0} / $wirdTarget',
      'style': widgetStyleJson(cfg),
      'at': clockNow().millisecondsSinceEpoch,
    };
    if (weather != null) {
      try {
        payload['weather'] = jsonDecode(weather);
      } catch (_) {}
    }
    final json = jsonEncode(payload);
    if (json == _last) return;
    _last = json;
    final merged = {...await _readBlob(), ...payload};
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
    final m = await _readBlob();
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

/// The widget's colours, photo crop, font and card shapes live in the settings, so the payload
/// carries a copy of them. Called when the person saves the widget tab.
Future<void> pushWidgetStyle() async {
  try {
    final cfg = SettingsStore.current.widget;
    final p = await SharedPreferences.getInstance();
    final m = await _readBlob();
    m['style'] = widgetStyleJson(cfg);
    m['city'] = cityLabel();
    await p.setString('widget-v1', jsonEncode(m));
    await widgetChannel.invokeMethod<void>('refresh');
  } catch (_) {}
}
