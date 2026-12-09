import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/mushaf_lines.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/screens/mushaf_skin.dart';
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
  testWidgets('صفحة المصحف بكل ثيم', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    await MushafLines.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);

    for (final t in themes) {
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
                child: MushafSkin(t: t, page: 3),
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      await expectLater(
          find.byType(Scaffold), matchesGoldenFile('goldens/mq_${t.id}.png'));
    }
  });

  testWidgets('كل الثيمات جنب بعض', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    await MushafLines.load();
    tester.view.physicalSize = const Size(1600, 1800);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);

    Widget cell(AppTheme t) => Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              Text(t.name,
                  style: TextStyle(
                      fontFamily: 'Amiri',
                      fontWeight: FontWeight.w700,
                      fontSize: 22,
                      color: t.gold)),
              const SizedBox(height: 4),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: 360,
                      height: 800,
                      child: MushafSkin(t: t, page: 3),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI', useMaterial3: true),
      home: Scaffold(
        backgroundColor: const Color(0xFF07090B),
        body: Column(
          children: [
            for (var r = 0; r < 2; r++)
              Expanded(
                child: Row(
                  children: [
                    for (var c = 0; c < 4; c++)
                      Expanded(child: cell(themes[r * 4 + c])),
                  ],
                ),
              ),
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/mq_set.png'));
  });
}
