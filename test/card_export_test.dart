import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/card_share.dart';
import 'package:baseera/clock.dart';
import 'package:baseera/hijri_card.dart';
import 'package:baseera/hijri_carousel.dart';
import 'package:baseera/settings.dart';
import 'package:baseera/theme.dart';

Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'AmiriQuran': ['assets/fonts/AmiriQuran.ttf'],
    'Ruqaa': ['assets/fonts/Ruqaa.ttf'],
    'Amiri': ['assets/fonts/Amiri.ttf'],
    'Roboto': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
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
  testWidgets('full card exports carry the handle', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    testNow = DateTime(2026, 12, 9, 15, 21, 30);
    SharedPreferences.setMockInitialValues({});
    await SettingsStore.load();
    final t = themeById(SettingsStore.current.theme);

    Future<void> shoot(Widget card, String name) async {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          backgroundColor: t.bgTop,
          body: Center(
            child: SizedBox(
              width: 360,
              child: RepaintBoundary(key: key, child: card),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      final bytes = await tester.runAsync(
        () => captureCard(key, t.card, pixelRatio: 2),
      );
      expect(bytes, isNotNull, reason: name);
      await File('/downloads/$name.png').writeAsBytes(bytes!);
    }

    await shoot(HijriDateCard(t: t, now: testNow), 'export_hijri_card');
    await shoot(RamadanCard(t: t, now: testNow), 'export_ramadan_card');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
