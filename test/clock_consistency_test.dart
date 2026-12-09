import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/clock.dart';
import 'package:baseera/icons.dart';
import 'package:baseera/main.dart';
import 'package:baseera/prayer.dart';
import 'package:baseera/settings.dart';
import 'package:baseera/util.dart';

Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'AmiriQuran': ['assets/fonts/AmiriQuran.ttf'],
    'Ruqaa': ['assets/fonts/Ruqaa.ttf'],
    'Amiri': ['assets/fonts/Amiri.ttf'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final path in e.value) {
      final f = File(path);
      if (!f.existsSync()) continue;
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await loader.load();
  }
}

void main() {
  // 2:27 PM: Fajr and Dhuhr are behind us, Asr (3:36) is next, Maghrib and Isha are ahead.
  // Every prayer row and the header must agree that it is 2:27 PM.
  setUp(() => testNow = DateTime(2026, 12, 9, 14, 27));
  tearDown(() => testNow = null);

  testWidgets('الصفوف و الهيدر بيتفقوا على نفس الساعة', (tester) async {
    await _fonts();
    SharedPreferences.setMockInitialValues({
      'guide-seen': true,
      'prayer-done': jsonEncode({
        '2026-12-9-fajr': true,
        '2026-12-9-dhuhr': true,
      }),
    });
    await SettingsStore.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const BaseeraApp());
    for (var i = 0; i < 20 && find.byType(SingleChildScrollView).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(milliseconds: 600));

    final clocks = find.byWidgetPredicate((w) => w is AppIcon && w.name == 'clock').evaluate().length;
    final asrNext = find.text('العصر').evaluate().isNotEmpty;
    final header = find
        .byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith('الأذان'))
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .toList();
    // ignore: avoid_print
    print('CLOCKS=$clocks ASR=$asrNext HEADERS=$header');
    expect(clocks, greaterThanOrEqualTo(2), reason: 'Asr, Maghrib and Isha are all still ahead');
    // The screen must agree with the pure calculation, not just with itself.
    final day = computeDay(30.0444, 31.2357, DateTime(2026, 12, 9, 14, 27), SettingsStore.current);
    final np = nextPrayer(day, DateTime(2026, 12, 9, 14, 27), null, null);
    final want = 'الأذان ${fmtTime(np.time)}';
    // ignore: avoid_print
    print('EXPECTED=$want GOT=$header');
    expect(header, contains(want),
        reason: 'the header must name the same next adhan the calculation does');
    // Nine minutes to Asr: a countdown reading a different clock would say an hour.
    expect(find.textContaining('باقي ساعة'), findsNothing,
        reason: 'the countdown must count from the same clock the rows use');
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/25_clock_consistency.png'));
  });
}
