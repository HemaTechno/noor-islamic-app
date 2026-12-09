import 'package:flutter_test/flutter_test.dart';
import 'package:baseera/prayer.dart';
import 'package:baseera/settings.dart';
import 'package:baseera/markaz.dart';

void main() {
  test('فروق دقايق المراكز عن القاهرة', () {
    final s = Settings();
    final d = DateTime(2026, 12, 9);
    final cairo = computeDay(30.044420, 31.235712, d, s);
    const keys = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
    for (final m in markaz) {
      final p = computeDay(m.lat, m.lon, d, s);
      final diffs = keys
          .map((k) => '$k:${p[k].difference(cairo[k]).inMinutes}')
          .join(' ');
      // ignore: avoid_print
      print('DIFF ${m.gov}|${m.name}| $diffs');
    }
  });
}
