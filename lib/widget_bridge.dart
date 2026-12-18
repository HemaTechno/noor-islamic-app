import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'net.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'location.dart';
import 'package:hijri/hijri_calendar.dart';

import 'reciter_photos.dart';
import 'prayer.dart';
import 'util.dart';
import 'settings.dart' hide fardKeys;
import './clock.dart';
import 'ayah_of_day.dart';

/// The home-screen widgets are native RemoteViews: they cannot run Dart, so the app keeps one
/// JSON blob in shared preferences (key `widget-v1`) and asks the launcher to redraw after it
/// changes. The Kotlin side reads the same key.
const widgetChannel = MethodChannel('com.hematechno.baseera/widget');

String? _last;

/// آخر محاولة كتابة لحمولة الودجت، وسبب فشلها لو فشلت. بتظهر في الإعدادات عشان
/// الودجت مايفضلش فاضي من غير ما نعرف ليه.
String widgetWriteNote = '';
String widgetPayloadNote = '';

/// بيلفّ نداء واحد: لو رمی بيسجّل اسمه ويرجّع null بدل ما يوقّع الكتابة كلها.
T? _guard<T>(String what, T Function() f) {
  try {
    return f();
  } catch (e) {
    if (!widgetWriteNote.contains(what)) {
      widgetWriteNote = widgetWriteNote.isEmpty ? what : '$widgetWriteNote · $what';
    }
    return null;
  }
}

void _payloadNote(Map<String, dynamic> m) {
  final times = m['times'];
  final n = times is Map ? times.length : 0;
  widgetPayloadNote =
      'next=${m['next'] ?? '-'} · nextAt=${m['nextAt'] ?? '-'} · times=$n';
}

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

/// كل ويدجت من الأربعة ليه ستايله: المفتاح هو اللي بيتحفظ في اللوحة، والقيمة
/// نفس بلوك الستايل. Kotlin بيقرأ ستايل الويدجت بتاعه هو الأول.
const widgetStyleIds = ['all', 'now', 'roofa', 'ayah', 'glass'];

Map<String, Object?> widgetStylesJson() {
  final st = SettingsStore.current;
  return {
    for (final id in widgetStyleIds)
      id: {
        ...widgetStyleJson(st.widgetStyleFor(id)),
        // custom = الشخص ظبط الويدجت ده بنفسه، فالكوتلن تطبّق الستايل؛
        // غير كده تسيب شكلها المعتمد.
        'custom': id == 'all' || st.widgetStyles.containsKey(id),
      },
  };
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
      'roofaDay': c.roofaDay,
      'roofaPrayer': c.roofaPrayer,
      'roofaTop': c.roofaTop,
      'roofaAccent': c.roofaAccent,
      'roofaCard': c.roofaCard,
      'roofaRadius': c.roofaRadius,
      'roofaInk': c.roofaInk,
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
    final r = await getWithRetry(uri, timeout: const Duration(seconds: 8));
    if (r == null || r.statusCode != 200) return;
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


/// How many days to the first of Ramadan, counted from today: 0 on the first day itself, and
/// -1 if the calendar could not answer. The widget's third face counts this down.
int daysToRamadan(DateTime now) {
  try {
    var d = DateTime(now.year, now.month, now.day);
    for (var i = 0; i < 400; i++) {
      final h = HijriCalendar.fromDate(d);
      if (h.hMonth == 9 && h.hDay == 1) return i;
      d = d.add(const Duration(days: 1));
    }
  } catch (_) {}
  return -1;
}

/// «١ رمضان ١٤٤٨ هـ · ١٨ فبراير» — the first of Ramadan as the app writes dates.
String ramadanDateLabel(DateTime now) {
  const months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  try {
    var d = DateTime(now.year, now.month, now.day);
    for (var i = 0; i < 400; i++) {
      final h = HijriCalendar.fromDate(d);
      if (h.hMonth == 9 && h.hDay == 1) {
        return '١ رمضان ${ar('${h.hYear}')} هـ · ${ar('${d.day}')} ${months[d.month - 1]}';
      }
      d = d.add(const Duration(days: 1));
    }
  } catch (_) {}
  return '';
}

/// The next seven days of adhan instants, which prayer and which recording, so the Android side
/// can wake at each one and play it through the app's own player. A week is the same reach the
/// scheduled notifications already have, so the two never disagree about how far ahead they go.
List<Map<String, Object?>>? _adhanCache;
String _adhanKey = '';

List<Map<String, Object?>> adhanPlan(DateTime now) {
  final s = SettingsStore.current;
  final key = '${dkOf(now)}|${s.alertsOn}|${s.alert}|${s.sound}';
  if (_adhanCache != null && _adhanKey == key) return _adhanCache!;
  final out = <Map<String, Object?>>[];
  if (s.alertsOn) {
    for (var i = 0; i < 7; i++) {
      final d = now.add(Duration(days: i));
      PrayerDay pd;
      try {
        pd = computeDay(Loc.lat, Loc.lon, d, s);
      } catch (_) {
        continue;
      }
      for (final k in fardKeys) {
        if (!(s.alert[k] ?? true)) continue;
        final sound = s.sound[k] ?? 'adhan_9';
        if (sound == 'none') continue;
        out.add({'at': pd[k].millisecondsSinceEpoch, 'sound': sound, 'key': k});
      }
    }
  }
  out.sort((a, b) => (a['at'] as int).compareTo(b['at'] as int));
  _adhanCache = out;
  _adhanKey = key;
  return out;
}

/// The iqama instants the phone should fire, prayer by prayer, for the next week. The countdown
/// card only counts: without an alarm of its own the iqama never played.
List<Map<String, Object?>> iqamaPlan(DateTime now) {
  final s = SettingsStore.current;
  final out = <Map<String, Object?>>[];
  if (!s.iqamaOn) return out;
  final sound = !s.iqamaSound ? 'none' : (s.iqamaTone ? 'iqama_tone' : 'iqama_1');
  for (var i = 0; i < 7; i++) {
    final d = now.add(Duration(days: i));
    PrayerDay pd;
    try {
      pd = computeDay(Loc.lat, Loc.lon, d, s);
    } catch (_) {
      continue;
    }
    for (final k in fardKeys) {
      final mins = s.iqamaMins[k] ?? 0;
      if (mins <= 0) continue;
      out.add({
        'at': pd[k].add(Duration(minutes: mins)).millisecondsSinceEpoch,
        'sound': sound,
        'key': k,
        'mins': mins,
      });
    }
  }
  out.sort((a, b) => (a['at'] as int).compareTo(b['at'] as int));
  return out;
}

/// The city name in the language chosen on the widget tab.
String cityLabel() => SettingsStore.current.cityLang == 'en' ? (_cityEn[Loc.label] ?? Loc.label) : Loc.label;

/// The Hijri line per civil day, today plus 45, so the widget never shows a frozen date.
Map<String, String> hijriDaysTable(DateTime now) {
  final out = <String, String>{};
  for (var i = 0; i <= 45; i++) {
    final d = DateTime(now.year, now.month, now.day + i);
    final key = '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    out[key] = hijriText(d, withYear: true);
  }
  return out;
}

Future<void> pushWidgetData({
  required PrayerDay today,
  PrayerDay? tomorrow,
  required NextPrayer next,
  required String hijri,
  String? city,
  int? wirdDone,
  int? wirdTarget,
}) async {
  widgetWriteNote = '';
  try {
    final mins = next.time.difference(clockNow()).inMinutes;
    final a = ayahOfDay(clockNow());
    final cfg = SettingsStore.current.widget;
    final p = await SharedPreferences.getInstance();
    var weather = p.getString('widget-weather');
    final payload = <String, Object?>{
      'hijri': hijri,
      // The Hijri line for the coming 45 civil days, keyed by the Gregorian day, plus the minute
      // of the day the Hijri date turns at maghrib. The widget picks its line from the table, so
      // it stays right for weeks with the app shut instead of freezing on the day the app was
      // last opened, and it still turns at maghrib.
      'hijriDays': hijriDaysTable(clockNow()),
      'hijriFlipMinute': today.maghrib.hour * 60 + today.maghrib.minute,
      // The same line after maghrib, for an old widget payload.
      'hijriNext': hijriText(
        DateTime(today.maghrib.year, today.maghrib.month, today.maghrib.day + 1),
        withYear: true,
      ),
      'maghribAt': today.maghrib.millisecondsSinceEpoch,
      // Sunrise, so the card's sky and its sun run from the real sunrise to the real sunset
      // instead of a fixed summer window.
      'sunriseAt': today.sunrise.millisecondsSinceEpoch,
      'greg': gregDay(clockNow()),
      // آية اليوم: بتتحسب هنا وبتتحفظ في الحمولة، فالويدجت ما بتحتاجش نت ولا تفتح التطبيق.
      'ayahOfDay': {
        'text': a.text,
        'ref': a.ref,
      },
      // The day name, for the hero widget's calligraphic line.
      'weekday': const ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد']
          [clockNow().weekday - 1],
      'city': city ?? cityLabel(),
      'next': next.key,
      'nextTime': fmtTime(next.time),
      'nextIn': mins < 0 ? 0 : mins,
      // The exact instant, so the widget's own chronometer can count down by itself
      // instead of being redrawn every minute.
      'nextAt': next.time.millisecondsSinceEpoch,
      // The previous prayer's instant, so the widget's arc can show how much of the interval
      // has passed without the app running.
      'prevAt': next.previous.millisecondsSinceEpoch,
      // The whole day's instants with the app's own labels, so the widget can move to the
      // next prayer by itself when the app is not running.
      'timesMs': {
        for (final k in fardKeys) k: {
          'ms': today[k].millisecondsSinceEpoch,
          'label': fmtTime(today[k]),
        },
        // الشروق مش من الفروض بس البطاقة بتعرضه، وكان ناقص فبيطلع «--:--»
        'sunrise': {
          'ms': today.sunrise.millisecondsSinceEpoch,
          'label': fmtTime(today.sunrise),
        },
      },
      // Tomorrow's five, so the widget rolls over to fajr at night with the app shut.
      if (tomorrow != null)
        'timesTomorrow': {
          for (final k in fardKeys) k: {
            'ms': tomorrow[k].millisecondsSinceEpoch,
            'label': fmtTime(tomorrow[k]),
          },
          'sunrise': {
            'ms': tomorrow.sunrise.millisecondsSinceEpoch,
            'label': fmtTime(tomorrow.sunrise),
          },
        },
      'times': {
        for (final k in fardKeys) k: fmtTime(today[k]),
      },
      // Ramadan, for the card's third face: how many days to the first of the month, and the
      // Gregorian day it lands on, so the widget shows it with the app closed.
      // The Hijri year's own start and length, so the widget's Ramadan face can count the days
      // gone by itself instead of freezing on the day the app was last opened.
      'hijriYearStartAt': hijriYearStart(clockNow()).millisecondsSinceEpoch,
      'hijriYearLen': hijriYearLength(clockNow()),
      'ramadanIn': daysToRamadan(clockNow()),
      'ramadanDate': ramadanDateLabel(clockNow()),
      // The adhan alarms on the Android side, so the app plays the adhan itself at the level
      // chosen in the settings even with the app shut.
      'adhan': _guard('adhanPlan', () => adhanPlan(clockNow())),
      'iqamaPlan': _guard('iqamaPlan', () => iqamaPlan(clockNow())),
      // The iqama minutes per prayer, so the native side can count down to the iqama itself
      // when the adhan alarm fires with the app shut.
      'iqama': {
        if (SettingsStore.current.iqamaOn)
          for (final k in fardKeys) k: SettingsStore.current.iqamaMins[k] ?? 15,
      },
      if (wirdTarget != null && wirdTarget > 0) 'wird': '${wirdDone ?? 0} / $wirdTarget',
      'style': widgetStyleJson(cfg),
      'styles': widgetStylesJson(),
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
    _payloadNote(merged);
    widgetWriteNote = widgetWriteNote.isEmpty ? 'تم' : 'تم ناقص: $widgetWriteNote';
    await p.setString('widget-v1', jsonEncode(merged));
    await widgetChannel.invokeMethod<void>('refresh');
  } catch (_) {
    // a widget that cannot refresh must never break the prayer screen
  }
}

/// يكتب خطة الأذان والإقامة من جديد ويطلب من أندرويد يعيد تسليح المنبهات.
///
/// التسليح كان بيحصل مرة واحدة بس: جوّه pushWidgetData، واللي بيتنادى من شاشة الصلوات
/// لوحدها. فلو التطبيق فتح على المصحف أو الأذكار أو الحديث — وده اللي بيحصل كل يوم —
/// المنبهات تفضل على خطة قديمة، ولما الخطة تخلص مفيش أي حاجة بتتنبّه تاني.
Future<void> refreshAlarmPlan() async {
  widgetWriteNote = '';
  try {
    final p = await SharedPreferences.getInstance();
    final m = await _readBlob();
    final now = clockNow();
    final s = SettingsStore.current;
    // كل نداء لوحده: لو واحد رمی، الباقي بيتكتب برضه. قبل كده كان try واحد حوالين الكل،
    // فأول استثناء كان بيمنع كتابة الحمولة خالص — والودجت يفضل على قيم التخطيط الافتراضي.
    final today = _guard('computeDay(today)', () => computeDay(Loc.lat, Loc.lon, now, s));
    final tomorrow = _guard(
        'computeDay(tomorrow)', () => computeDay(Loc.lat, Loc.lon, now.add(const Duration(days: 1)), s));
    if (today != null) {
      m['times'] = _guard('times', () => {for (final k in fardKeys) k: fmtTime(today[k])});
      m['timesMs'] = _guard('timesMs', () => {
            for (final k in fardKeys)
              k: {
                'ms': today[k].millisecondsSinceEpoch,
                'label': fmtTime(today[k]),
              },
            'sunrise': {
              'ms': today.sunrise.millisecondsSinceEpoch,
              'label': fmtTime(today.sunrise),
            },
          });
      m['maghribAt'] = _guard('maghribAt', () => today.maghrib.millisecondsSinceEpoch);
      m['sunriseAt'] = _guard('sunriseAt', () => today.sunrise.millisecondsSinceEpoch);
      m['hijriFlipMinute'] =
          _guard('hijriFlipMinute', () => today.maghrib.hour * 60 + today.maghrib.minute);
    }
    if (tomorrow != null) {
      m['timesTomorrow'] = _guard('timesTomorrow', () => {
            for (final k in fardKeys)
              k: {
                'ms': tomorrow[k].millisecondsSinceEpoch,
                'label': fmtTime(tomorrow[k]),
              },
            'sunrise': {
              'ms': tomorrow.sunrise.millisecondsSinceEpoch,
              'label': fmtTime(tomorrow.sunrise),
            },
          });
    }
    if (today != null) {
      final next = _guard('nextPrayer', () => nextPrayer(today, now, null, tomorrow));
      if (next != null) {
        m['next'] = next.key;
        m['nextTime'] = _guard('nextTime', () => fmtTime(next.time));
        m['nextAt'] = _guard('nextAt', () => next.time.millisecondsSinceEpoch);
        m['prevAt'] = _guard('prevAt', () => next.previous.millisecondsSinceEpoch);
        m['nextIn'] =
            _guard('nextIn', () => next.time.difference(now).inMinutes.clamp(0, 100000));
      }
    }
    m['greg'] = _guard('greg', () => gregDay(now));
    m['weekday'] = _guard('weekday', () => const [
          'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'
        ][now.weekday - 1]);
    m['hijri'] = _guard('hijri', () => hijriText(now, withYear: true));
    m['hijriDays'] = _guard('hijriDays', () => hijriDaysTable(now));
    m['ramadanIn'] = _guard('ramadanIn', () => daysToRamadan(now));
    m['ramadanDate'] = _guard('ramadanDate', () => ramadanDateLabel(now));
    m['at'] = now.millisecondsSinceEpoch;
    final adhan = _guard('adhanPlan', () => adhanPlan(now));
    if (adhan != null) m['adhan'] = adhan;
    final iqamaPlanNow = _guard('iqamaPlan', () => iqamaPlan(now));
    if (iqamaPlanNow != null) m['iqamaPlan'] = iqamaPlanNow;
    m['iqama'] = {
      if (SettingsStore.current.iqamaOn)
        for (final k in fardKeys) k: SettingsStore.current.iqamaMins[k] ?? 15,
    };
    _payloadNote(m);
    await p.setString('widget-v1', jsonEncode(m));
    widgetWriteNote = widgetWriteNote.isEmpty ? 'تم' : 'تم ناقص: $widgetWriteNote';
    await widgetChannel.invokeMethod<void>('refresh');
  } catch (e) {
    widgetWriteNote = 'فشلت الكتابة: $e';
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
  String? reciterId,
  required bool playing,
  required double progress,
  int posMs = 0,
  int durMs = 0,
}) async {
  try {
    final p = await SharedPreferences.getInstance();
    final m = await _readBlob();
    m['quran'] = {
      'title': title,
      'reciter': reciter,
      // مسار صورة الشيخ في الأصول، عشان الودجت يرسمها بنفسه والتطبيق مقفول.
      if (reciterId != null) 'photo': reciterPhoto(reciterId),
      'playing': playing,
      'progress': (progress * 100).clamp(0, 100).round(),
      // The two ends of the bar as clock text, and the raw numbers for the bar itself.
      'posMs': posMs < 0 ? 0 : posMs,
      'durMs': durMs < 0 ? 0 : durMs,
      'elapsed': quranClock(posMs),
      'total': quranClock(durMs),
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
    m['styles'] = widgetStylesJson();
    m['city'] = cityLabel();
    await p.setString('widget-v1', jsonEncode(m));
    await widgetChannel.invokeMethod<void>('refresh');
  } catch (_) {}
}

/// "3:07" — the widget's own clock text: Latin digits, minutes and seconds, hours only when needed.
String quranClock(int ms) {
  final t = (ms / 1000).round();
  final h = t ~/ 3600;
  final m = (t % 3600) ~/ 60;
  final s = t % 60;
  String two(int v) => v < 10 ? '0$v' : '$v';
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

/// The instant 1 Muharram of the Hijri year that [day] falls in began, and how many days that
/// year has: the widget draws the year's own progress from these two without the app running.
DateTime hijriYearStart(DateTime day) {
  var d = DateTime(day.year, day.month, day.day);
  for (var i = 0; i < 400; i++) {
    final h = HijriCalendar.fromDate(d);
    if (h.hMonth == 1 && h.hDay == 1) break;
    d = d.subtract(const Duration(days: 1));
  }
  return d;
}

int hijriYearLength(DateTime day) {
  var d = DateTime(day.year, day.month, day.day);
  for (var i = 0; i < 400; i++) {
    final h = HijriCalendar.fromDate(d);
    if (i > 0 && h.hMonth == 1 && h.hDay == 1) return i + _hijriDayOfYear(day);
    d = d.add(const Duration(days: 1));
  }
  return 354;
}

int _hijriDayOfYear(DateTime day) {
  var d = DateTime(day.year, day.month, day.day);
  var n = 0;
  for (var i = 0; i < 400; i++) {
    final h = HijriCalendar.fromDate(d);
    if (h.hMonth == 1 && h.hDay == 1) return n;
    d = d.subtract(const Duration(days: 1));
    n++;
  }
  return 0;
}

