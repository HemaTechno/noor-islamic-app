import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/prayer.dart';
import 'package:baseera/settings.dart';

void main() {
  final s = Settings()
    ..iqamaOn = true
    ..iqamaMins = {'fajr': 20, 'dhuhr': 15, 'asr': 15, 'maghrib': 10, 'isha': 15};
  final day = computeDay(30.04, 31.24, DateTime(2026, 12, 9), s);

  test('the iqama window opens at the adhan and closes at the iqama', () {
    final w = iqamaWindow(day, day.dhuhr, s);
    expect(w, isNotNull);
    expect(w!.key, 'dhuhr');
    expect(w.at, day.dhuhr.add(const Duration(minutes: 15)));
    // Inside the window, a minute before the iqama.
    expect(iqamaWindow(day, day.dhuhr.add(const Duration(minutes: 14)), s)?.key, 'dhuhr');
    // The iqama itself is the end of it.
    expect(iqamaWindow(day, day.dhuhr.add(const Duration(minutes: 15)), s), isNull);
    // Before the adhan there is no window at all.
    expect(iqamaWindow(day, day.dhuhr.subtract(const Duration(minutes: 1)), s), isNull);
  });

  test('no window when the iqama is switched off', () {
    final off = Settings()..iqamaOn = false;
    expect(iqamaWindow(day, day.dhuhr, off), isNull);
  });

  test('outside every window the standing notification counts to the adhan', () {
    expect(iqamaWindow(day, day.asr.subtract(const Duration(hours: 3)), s), isNull);
  });
}
