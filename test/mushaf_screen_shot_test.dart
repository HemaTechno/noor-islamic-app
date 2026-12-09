import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/mushaf_lines.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/screens/quran.dart';
import 'package:baseera/theme.dart';

Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'AmiriQuran': ['assets/fonts/AmiriQuran.ttf'],
    'Amiri': ['assets/fonts/Amiri.ttf'],
  };
  for (final e in families.entries) {
    final l = FontLoader(e.key);
    for (final p in e.value) {
      l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await l.load();
  }
}

void main() {
  testWidgets('شاشة المصحف بالتصميم الجديد', (tester) async {
    SharedPreferences.setMockInitialValues({'mushaf-page': 3});
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    await MushafLines.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    final t = themeById('light');

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI', useMaterial3: true),
      home: Scaffold(
        body: SizedBox(
          width: 1080,
          height: 2400,
          child: FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(
              width: 393,
              height: 873,
              child: Mushaf(t: t, startPage: 3, fullscreen: true),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/mq_screen.png'));

    final dark = themeById('nest');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI', useMaterial3: true, brightness: Brightness.dark),
      home: Scaffold(
        backgroundColor: dark.bgBottom,
        body: SizedBox(
          width: 1080,
          height: 2400,
          child: FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(
              width: 393,
              height: 873,
              child: Mushaf(t: dark, startPage: 3, fullscreen: true),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/mq_screen_dark.png'));
  });
}
