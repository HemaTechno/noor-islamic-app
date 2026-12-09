import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Renders the standing notification card as `notif_status.xml` lays it out, at real device
/// pixels, so the layout can be judged before it goes into a build. It is a render of the
/// layout, not a screenshot of the shade.
Future<void> _fonts() async {
  const families = {
    'UIR': ['assets/fonts/UIReg.ttf'],
    'UIB': ['assets/fonts/UIBold.ttf'],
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
  testWidgets('إشعار الصلاة القادمة', (tester) async {
    await _fonts();
    tester.view.physicalSize = const Size(1080, 480);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    const gold = Color(0xFFE8C87A);
    const cream = Color(0xFFF6F1E7);
    const card = Color(0xFF12203A);

    Widget label(String s, double size, Color c, {bool bold = false}) => Text(
          s,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontFamily: bold ? 'UIB' : 'UIR', fontSize: size, color: c, height: 1.35),
        );

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI', useMaterial3: true, brightness: Brightness.dark),
      home: Material(color: const Color(0xFF0B0B0E), child: Directionality(
        textDirection: TextDirection.rtl,
        child: ColoredBox(
          color: const Color(0xFF0B0B0E),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Align(
              alignment: Alignment.topCenter,
              child: Material(
                color: Colors.transparent,
                child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 10),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18)),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          ClipOval(
                            child: Image(
                                image: MemoryImage(File('assets/logo.png').readAsBytesSync()),
                                width: 26,
                                height: 26,
                                fit: BoxFit.cover),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                label('الصلاة القادمة', 11, gold),
                                const SizedBox(height: 2),
                                label('الفجر · الساعة ٥:١٠ ص', 14, cream, bold: true),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: label('4:21:20', 17, cream, bold: true),
                    ),
                  ],
                ),
              ),
              ),
            ),
          ),
        ),
      )),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.runAsync(() async {
      await precacheImage(
          MemoryImage(File('assets/logo.png').readAsBytesSync()),
          tester.element(find.byType(MaterialApp)));
    });
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/notif_status.png'));
  });
}
