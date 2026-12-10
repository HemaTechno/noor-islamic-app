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
  testWidgets('خطوط', (tester) async {
    await _load('Ruqaa', ['assets/fonts/Ruqaa.ttf']);
    await _load('Amiri', ['assets/fonts/Amiri.ttf']);
    await _load('AmiriQuran', ['assets/fonts/AmiriQuran.ttf']);
    await _load('UI', ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf']);
    tester.view.physicalSize = const Size(900, 500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: const Color(0xFF0B1410),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final f in ['Ruqaa', 'Amiri', 'AmiriQuran', 'UI'])
            Text('سورة الملك', style: TextStyle(fontFamily: f, fontSize: 56, color: const Color(0xFFD9B26A))),
        ]),
      ),
    ));
    await expectLater(find.byType(Container).first, matchesGoldenFile('goldens/tmp_font.png'));
  });
}
