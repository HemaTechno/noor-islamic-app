import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _load(String fam, List<String> paths) async {
  final l = FontLoader(fam);
  for (final p in paths) {
    l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
  }
  await l.load();
}

void main() {
  testWidgets('probe', (tester) async {
    await _load('UI', ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf']);
    await _load('Ruqaa', ['assets/fonts/ArefRuqaa-Bold.ttf']);
    await _load('Rakkas', ['assets/fonts/Rakkas-Regular.ttf']);
    await _load('Lalezar', ['assets/fonts/Lalezar-Regular.ttf']);
    await _load('Jomhuria', ['assets/fonts/Jomhuria-Regular.ttf']);
    await _load('Amiri', ['assets/fonts/Amiri-Bold.ttf']);
    tester.view.physicalSize = const Size(1080, 1400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    Widget row(String fam) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text('الأحد — الأربعاء',
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: fam, fontSize: 56, color: Colors.white)),
        );
    await tester.pumpWidget(MaterialApp(
      home: ColoredBox(
        color: const Color(0xFF232733),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              row('Ruqaa'), row('Rakkas'), row('Lalezar'), row('Jomhuria'), row('Amiri'),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/font_probe.png'));
  });
}
