import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';

import 'package:baseera/app_icon.dart';
import 'package:baseera/settings.dart';

void main() {
  testWidgets('the icon previews are bundled', (tester) async {
    for (final v in appIconVariants) {
      final data = await rootBundle.load('assets/icons/icon_${v.id}.png');
      expect(data.lengthInBytes, greaterThan(1000), reason: v.id);
    }
  });

  test('the occasion icon follows the hijri calendar for a whole year', () {
    var ramadan = 0, fitr = 0, adha = 0;
    final start = DateTime(2026, 1, 1);
    for (var i = 0; i < 400; i++) {
      final d = start.add(Duration(days: i));
      final h = HijriCalendar.fromDate(d);
      final id = autoIconId(d);
      final isRamadan = h.hMonth == 9;
      final isFitr = h.hMonth == 10 && h.hDay <= 3;
      final isAdha = h.hMonth == 12 && h.hDay >= 10 && h.hDay <= 13;
      if (isRamadan) {
        ramadan++;
        expect(id, 'ramadan', reason: '$d');
      } else if (isFitr) {
        fitr++;
        expect(id, 'fitr', reason: '$d');
      } else if (isAdha) {
        adha++;
        expect(id, 'adha', reason: '$d');
      } else {
        expect(id, 'default', reason: '$d');
      }
    }
    expect(ramadan, inInclusiveRange(29, 30));
    expect(fitr, 3);
    expect(adha, 4);
  });

  test('a manual pick wins over the calendar', () {
    final s = Settings()..iconMode = 'fitr';
    final ramadanDay = DateTime(2026, 3, 1);
    expect(autoIconId(ramadanDay), 'ramadan');
    expect(wantedIcon(s, ramadanDay), 'fitr');
    s.iconMode = 'auto';
    expect(wantedIcon(s, ramadanDay), 'ramadan');
  });
}
