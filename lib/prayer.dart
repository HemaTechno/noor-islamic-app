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

/// The last days computed, so a rebuild does not recompute the same day again. The app asks
/// for today, tomorrow and yesterday on every tick and on every screen that shows a time.
final Map<String, PrayerDay> _dayCache = {};

PrayerDay computeDay(double lat, double lon, DateTime date, Settings s) {
  final key = '${date.year}-${date.month}-${date.day}|${lat.toStringAsFixed(3)}|'
      '${lon.toStringAsFixed(3)}|${s.method}|${s.madhab}|${s.adjust}';
  final hit = _dayCache[key];
  if (hit != null) return hit;
  final out = _computeDay(lat, lon, date, s);
  if (_dayCache.length > 90) _dayCache.remove(_dayCache.keys.first);
  _dayCache[key] = out;
  return out;
}

PrayerDay _computeDay(double lat, double lon, DateTime date, Settings s) {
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

/// The Hijri day starts at maghrib, not at midnight: once the maghrib the app itself
/// computed has passed, the date shown is the next Hijri day.
/// The Hijri day turns at maghrib: the Islamic day starts there, so after maghrib the card
/// already shows the next day's date. [maghrib] is the day's own maghrib instant.
DateTime hijriDayAt(DateTime now, DateTime? maghrib) {
  final day = (maghrib != null && !now.isBefore(maghrib))
      ? DateTime(now.year, now.month, now.day + 1)
      : now;
  // تعديل الشخص: تقويم المسجد أو البلد ممكن يفرق يوم عن الحساب.
  final shift = SettingsStore.current.hijriShift;
  return shift == 0 ? day : DateTime(day.year, day.month, day.day + shift);
}

String hijriText(DateTime d, {bool withYear = false, DateTime? maghrib}) {
  try {
    HijriCalendar.language = 'ar';
    final h = HijriCalendar.fromDate(hijriDayAt(d, maghrib));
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

/// The prayer whose adhan has just gone and whose iqama has not come yet, with the iqama
/// instant. Null when we are not inside that window, so the standing notification knows which
/// countdown to show.
({String key, DateTime at})? iqamaWindow(PrayerDay today, DateTime now, Settings s) {
  if (!s.iqamaOn) return null;
  for (final k in fardKeys) {
    final at = today[k].add(Duration(minutes: s.iqamaMins[k] ?? 15));
    if (!now.isBefore(today[k]) && now.isBefore(at)) return (key: k, at: at);
  }
  return null;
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

// ── streak (same maths as main's streakStats) ────────────────────────────────
class StreakWeek {
  final String label;
  final int count;
  final bool full, today;
  const StreakWeek(this.label, this.count, this.full, this.today);
}

/// The sunnah streak, kept apart from the fard one as he asked: a day counts only when every
/// sunnah row of that day is ticked.
StreakStats sunnahStreakStats(Map<String, bool> done, DateTime now, int rows) {
  final counts = <String, int>{};
  done.forEach((key, v) {
    final m = RegExp(r'^(\d+)-(\d+)-(\d+)-(.+)$').firstMatch(key);
    if (m == null || !m.group(4)!.startsWith('sun-')) return;
    final dk = '${m.group(1)}-${m.group(2)}-${m.group(3)}';
    counts[dk] = (counts[dk] ?? 0) + (v ? 1 : 0);
  });
  return _streakFrom(counts, now, rows <= 0 ? 1 : rows);
}

class StreakStats {
  final int cur, best, doneToday;
  final List<StreakWeek> week;
  const StreakStats(this.cur, this.best, this.doneToday, this.week);
}

const fardKeys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

String dkOf(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// The fard streak. Only the five prayers count: a sunnah row («sun-fajr» and the rest) used to
/// pass the same regex and was counted as a fard, so five sunnah marks made a "full day".
StreakStats streakStats(Map<String, bool> done, DateTime now) {
  final counts = <String, int>{};
  done.forEach((key, v) {
    final m = RegExp(r'^(\d+)-(\d+)-(\d+)-(.+)$').firstMatch(key);
    if (m == null || !fardKeys.contains(m.group(4))) return;
    final dk = '${m.group(1)}-${m.group(2)}-${m.group(3)}';
    counts[dk] = (counts[dk] ?? 0) + (v ? 1 : 0);
  });
  return _streakFrom(counts, now, fardKeys.length);
}

/// The shared streak maths: a day is "full" when it reached [need] marks.
StreakStats _streakFrom(Map<String, int> counts, DateTime now, int need) {
  final full = counts.entries.where((e) => e.value >= need).map((e) => e.key).toSet();
  DateTime toDate(String dk) {
    final p = dk.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  }

  String step(String dk, int n) => dkOf(toDate(dk).add(Duration(days: n)));

  var cur = 0;
  var cursor = dkOf(now);
  if (!full.contains(cursor)) cursor = step(cursor, -1);
  while (full.contains(cursor)) {
    cur++;
    cursor = step(cursor, -1);
  }
  var best = 0;
  for (final dk in full) {
    if (full.contains(step(dk, -1))) continue;
    var n = 0;
    var x = dk;
    while (full.contains(x)) {
      n++;
      x = step(x, 1);
    }
    if (n > best) best = n;
  }
  // Indexed by DateTime.weekday - 1: Monday .. Sunday.
  const labels = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
  final week = <StreakWeek>[];
  for (var i = 6; i >= 0; i--) {
    final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
    final dk = dkOf(d);
    week.add(StreakWeek(labels[d.weekday - 1], counts[dk] ?? 0, full.contains(dk), i == 0));
  }
  return StreakStats(cur, best > cur ? best : cur, counts[dkOf(now)] ?? 0, week);
}
