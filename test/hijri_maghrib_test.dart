import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';

import 'package:baseera/prayer.dart';
import 'package:baseera/widget_bridge.dart';

void main() {
  test('the Hijri day turns at maghrib, not at midnight', () {
    final maghrib = DateTime(2026, 12, 9, 17, 2);
    final before = DateTime(2026, 12, 9, 16, 59);
    final after = DateTime(2026, 12, 9, 17, 3);
    // Before maghrib the day is the calendar date; after it, the next one.
    expect(
      HijriCalendar.fromDate(hijriDayAt(before, maghrib)).hDay,
      HijriCalendar.fromDate(before).hDay,
    );
    expect(
      HijriCalendar.fromDate(hijriDayAt(after, maghrib)).hDay,
      HijriCalendar.fromDate(DateTime(2026, 12, 10)).hDay,
    );
    expect(hijriText(before, maghrib: maghrib), isNot(hijriText(after, maghrib: maghrib)));
  });

  test('before maghrib the day is still the one that started yesterday evening', () {
    final maghrib = DateTime(2026, 12, 9, 17, 2);
    final morning = DateTime(2026, 12, 9, 6, 0);
    expect(
      HijriCalendar.fromDate(hijriDayAt(morning, maghrib)).hDay,
      HijriCalendar.fromDate(DateTime(2026, 12, 9)).hDay,
    );
    // ...and the same morning a day later is already the next Hijri day.
    expect(
      HijriCalendar.fromDate(hijriDayAt(DateTime(2026, 12, 9, 18, 0), maghrib)).hDay,
      HijriCalendar.fromDate(DateTime(2026, 12, 10)).hDay,
    );
  });

  test('with no maghrib the plain calendar day is used', () {
    final noon = DateTime(2026, 12, 9, 12, 0);
    expect(hijriDayAt(noon, null), noon);
    expect(hijriText(noon), hijriText(noon, maghrib: DateTime(2026, 12, 9, 23, 59)));
  });

  test('the widget table holds the coming days, so the widget is not stuck on an old date', () {
    final t = hijriDaysTable(DateTime(2026, 12, 9, 9, 0));
    expect(t.length, 46);
    expect(t['2026-12-09'], isNotEmpty);
    expect(t['2027-01-23'], isNotEmpty, reason: '45 days after 9 December');
    expect(t['2026-12-09'], isNot(t['2026-12-10']));
  });

  test('the widget clock text is Latin, with hours only when there are hours', () {
    expect(quranClock(0), '0:00');
    expect(quranClock(65000), '1:05');
    expect(quranClock(3661000), '1:01:01');
    expect(quranClock(-5), '0:00');
  });
}
