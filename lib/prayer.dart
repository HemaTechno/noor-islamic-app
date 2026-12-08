import 'package:adhan_dart/adhan_dart.dart';
import 'package:hijri/hijri_calendar.dart';

import 'settings.dart';
import 'util.dart';
import 'theme.dart';

class PrayerDay {
  final DateTime fajr, sunrise, dhuhr, asr, maghrib, isha, midnight, lastThird;
  PrayerDay({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.midnight,
    required this.lastThird,
  });

  DateTime operator [](String k) => switch (k) {
        'fajr' => fajr,
        'sunrise' => sunrise,
        'dhuhr' => dhuhr,
        'asr' => asr,
        'maghrib' => maghrib,
        'isha' => isha,
        _ => fajr,
      };
}

CalculationParameters _params(Settings s) {
  CalculationParameters p;
  switch (s.method) {
    case 'MuslimWorldLeague':
      p = CalculationMethodParameters.muslimWorldLeague();
      break;
    case 'UmmAlQura':
      p = CalculationMethodParameters.ummAlQura();
      break;
    case 'Karachi':
      p = CalculationMethodParameters.karachi();
      break;
    case 'Dubai':
      p = CalculationMethodParameters.dubai();
      break;
    case 'Qatar':
      p = CalculationMethodParameters.qatar();
      break;
    case 'Kuwait':
      p = CalculationMethodParameters.kuwait();
      break;
    case 'NorthAmerica':
      p = CalculationMethodParameters.northAmerica();
      break;
    case 'Singapore':
      p = CalculationMethodParameters.singapore();
      break;
    case 'MoonsightingCommittee':
      p = CalculationMethodParameters.moonsightingCommittee();
      break;
    case 'Turkey':
      p = CalculationMethodParameters.turkiye();
      break;
    default:
      p = CalculationMethodParameters.egyptian();
  }
  p.madhab = s.madhab == 'hanafi' ? Madhab.hanafi : Madhab.shafi;
  final adj = s.adjust;
  p.adjustments = {
    Prayer.fajr: adj['fajr'] ?? 0,
    Prayer.sunrise: adj['sunrise'] ?? 0,
    Prayer.dhuhr: adj['dhuhr'] ?? 0,
    Prayer.asr: adj['asr'] ?? 0,
    Prayer.maghrib: adj['maghrib'] ?? 0,
    Prayer.isha: adj['isha'] ?? 0,
  };
  return p;
}

PrayerDay computeDay(double lat, double lon, DateTime date, Settings s) {
  final t = PrayerTimes(
    coordinates: Coordinates(lat, lon),
    date: DateTime(date.year, date.month, date.day),
    calculationParameters: _params(s),
    precision: false,
  );
  final sun = SunnahTimes(t);
  // adhan_dart returns UTC instants; the app works in the phone's own timezone.
  return PrayerDay(
    fajr: t.fajr.toLocal(),
    sunrise: t.sunrise.toLocal(),
    dhuhr: t.dhuhr.toLocal(),
    asr: t.asr.toLocal(),
    maghrib: t.maghrib.toLocal(),
    isha: t.isha.toLocal(),
    midnight: sun.middleOfTheNight.toLocal(),
    lastThird: sun.lastThirdOfTheNight.toLocal(),
  );
}

/// ٥:٢٧ ص — the same shape the app already shows.
String fmtTime(DateTime d) {
  var h = d.hour % 12;
  if (h == 0) h = 12;
  final m = d.minute.toString().padLeft(2, '0');
  final suffix = d.hour < 12 ? 'ص' : 'م';
  return '${ar('$h')}:${ar(m)} $suffix';
}

String hijriText(DateTime d, {bool withYear = false}) {
  try {
    HijriCalendar.language = 'ar';
    final h = HijriCalendar.fromDate(d);
    final month = h.getLongMonthName();
    final day = ar('${h.hDay}');
    if (withYear) return '$day $month ${ar('${h.hYear}')} هـ';
    return '$day $month';
  } catch (_) {
    return '';
  }
}

String gregText(DateTime d) {
  const months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  const days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  return '${days[d.weekday - 1]} ${ar('${d.day}')} ${months[d.month - 1]}';
}

class NextPrayer {
  final String key;
  final DateTime time;
  final DateTime previous;
  const NextPrayer(this.key, this.time, this.previous);
}

NextPrayer nextPrayer(PrayerDay today, DateTime now, PrayerDay? yesterday, PrayerDay? tomorrow) {
  for (final k in prayerKeys) {
    if (today[k].isAfter(now)) {
      final i = prayerKeys.indexOf(k);
      final prev = i > 0
          ? today[prayerKeys[i - 1]]
          : (yesterday?.isha ?? now.subtract(const Duration(hours: 8)));
      return NextPrayer(k, today[k], prev);
    }
  }
  final fajr = tomorrow?.fajr ?? today.fajr.add(const Duration(days: 1));
  return NextPrayer('fajr', fajr, today.isha);
}
