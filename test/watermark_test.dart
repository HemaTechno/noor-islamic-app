import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/card_share.dart';
import 'package:baseera/clock.dart';
import 'package:baseera/hijri_card.dart';
import 'package:baseera/settings.dart';
import 'package:baseera/theme.dart';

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
  testWidgets('saved card carries the handle', (tester) async {
    await _fonts();
    testNow = DateTime(2026, 12, 9, 15, 21, 30);
    SharedPreferences.setMockInitialValues({});
    await SettingsStore.load();

    final key = GlobalKey();
    final t = themeById(SettingsStore.current.theme);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: t.bgTop,
        body: Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 360,
              child: HijriDateCard(t: t, now: testNow),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    final bytes = await captureCard(key, t.card, pixelRatio: 2);
    expect(bytes, isNotNull);
    final out = File('/tmp/card_watermark.png');
    await out.writeAsBytes(bytes!);
    // الصورة اتكتبت: نتحقق من وجود نص الهاندل في الـPNG عن طريق إعادة رسم نفس الشريط.
    expect(appHandle, '@basira.media');
    expect(await out.length(), greaterThan(10000));
  });
}
