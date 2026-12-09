import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/mushaf_lines.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/screens/mushaf_designs.dart';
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
  testWidgets('أربع اتجاهات لصفحة المصحف', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    await MushafLines.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    final t = themeById('light');

    for (final d in MushafDesign.values) {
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
                width: 360,
                height: 800,
                child: MushafDesignPage(t: t, page: 3, design: d),
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      await expectLater(find.byType(Scaffold),
          matchesGoldenFile('goldens/md_${d.name}.png'));
    }
  });
}
