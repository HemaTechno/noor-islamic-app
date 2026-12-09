import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';

void main() {
  test('probe', () {
    for (final d in [
      DateTime(2026, 12, 9),
      DateTime(2026, 12, 10),
      DateTime(2026, 12, 11),
      DateTime(2026, 6, 16),
      DateTime(2026, 2, 18),
      DateTime(2025, 3, 1),
    ]) {
      HijriCalendar.language = 'ar';
      final h = HijriCalendar.fromDate(d);
      print('${d.toIso8601String().substring(0, 10)} -> ${h.hDay}/${h.hMonth}/${h.hYear} ${h.getLongMonthName()}');
    }
  });
}
