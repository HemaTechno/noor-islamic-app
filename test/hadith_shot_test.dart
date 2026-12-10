import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/screens/hadith.dart';
import 'package:baseera/theme.dart';
import 'package:baseera/util.dart';

Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'Amiri': ['assets/fonts/Amiri.ttf', 'assets/fonts/Amiri-Bold.ttf'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final path in e.value) {
      loader.addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(() async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
  });

  testWidgets('شاشة الحديث من غير فراغ فوق', (tester) async {
    final t = themeById('nest');
    tester.view.physicalSize = const Size(393, 873);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 44);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI', useMaterial3: true, brightness: Brightness.dark),
      home: Scaffold(
        backgroundColor: t.bgBottom,
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              SizedBox(height: 44 + ds.bar + 22),
              Expanded(child: ClipRect(child: HadithView(t: t))),
            ],
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/hadith_books.png'));
  });
}
