import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Three type treatments of the same widget layout, dark only, so one can be picked.
/// 1 Arabic-Indic numerals in the app's own UI face, 2 Latin numerals in Amiri, 3 all Amiri.
Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'Amiri': ['assets/fonts/Amiri.ttf', 'assets/fonts/Amiri-Bold.ttf'],
    'Display': ['assets/fonts/Rakkas-Regular.ttf'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final path in e.value) {
      loader.addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
    }
    await loader.load();
  }
}

const _prayers = [
  ('الفجر', '٠٤:٥٧', true),
  ('الشروق', '٠٦:٣٢', false),
  ('الظهر', '٠١:٠٨', false),
  ('العصر', '٠٤:٤٦', false),
  ('المغرب', '٠٧:٤٥', false),
  ('العشاء', '٠٩:٠٩', false),
];

Widget _hero({
  required String clock,
  required String uiFace,
  required String clockFace,
  required bool clockBold,
  required Color ink,
  required Color faint,
  List<String> times = const [],
}) {
  Widget pill(String s, String face) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFF4B2BD8),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(s,
            style: TextStyle(
                fontFamily: face, fontSize: 12.5, height: 1.25, color: Colors.white)),
      );

  final rows = times.isEmpty ? _prayers : [
    for (var i = 0; i < _prayers.length; i++)
      (_prayers[i].$1, times[i], _prayers[i].$3),
  ];

  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('١٧ أكتوبر ٢٠٢٦',
              style: TextStyle(fontFamily: uiFace, fontSize: 9.5, color: faint, height: 1.2)),
          Container(
              width: 0.8,
              height: 10,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: faint),
          Text('٤ ربيع الآخر ١٤٤٨',
              style: TextStyle(fontFamily: uiFace, fontSize: 9.5, color: faint, height: 1.2)),
        ],
      ),
      const SizedBox(height: 2),
      SizedBox(
        height: 104,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Text(clock,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    fontFamily: clockFace,
                    fontSize: 64,
                    height: 1,
                    letterSpacing: -2,
                    color: ink.withValues(alpha: 0.62),
                    fontWeight: clockBold ? FontWeight.w700 : FontWeight.w400,
                    shadows: [
                      Shadow(
                          color: Colors.black.withValues(alpha: 0.30),
                          blurRadius: 6,
                          offset: const Offset(0, 2)),
                    ])),
            Transform.translate(
              offset: const Offset(0, 10),
              child: Text('الأحد',
                  maxLines: 1,
                  style: TextStyle(
                      fontFamily: 'Display',
                      fontSize: 80,
                      height: 1.05,
                      color: ink,
                      shadows: [
                        Shadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 3)),
                      ])),
            ),
          ],
        ),
      ),
      const SizedBox(height: 2),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final p in rows)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.$1,
                    style: TextStyle(fontFamily: uiFace, fontSize: 10, color: faint, height: 1.2)),
                const SizedBox(height: 1),
                p.$3
                    ? pill(p.$2, uiFace)
                    : Text(p.$2,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                            fontFamily: uiFace,
                            fontSize: 12.5,
                            height: 1.25,
                            letterSpacing: 0.2,
                            color: ink,
                            fontWeight: FontWeight.w700)),
              ],
            ),
        ],
      ),
    ],
  );
}

void main() {
  testWidgets('ودجت الرئيسية — ثلاث معالجات خطية', (tester) async {
    await _fonts();
    tester.view.physicalSize = const Size(1080, 660);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    const pale = Color(0xFFEDE4F5);
    const faint = Color(0xFFD9CCE6);

    Widget shot(Widget hero) => Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF3A3F4E), Color(0xFF232733)],
              ),
            ),
            child: Center(child: hero),
          ),
        );

    Future<void> render(String name, Widget hero) async {
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'UI', useMaterial3: true, brightness: Brightness.dark),
        home: Material(
          color: Colors.black,
          child: Center(
            child: SizedBox(width: 322, height: 176, child: shot(hero)),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
    }

    // 1: Arabic-Indic numerals in the app's own UI face.
    await render(
        'hero_v1_arabic',
        _hero(
            clock: '٩:٠٩',
            uiFace: 'UI',
            clockFace: 'UI',
            clockBold: true,
            ink: pale,
            faint: faint,
            times: const ['٠٤:٥٧', '٠٦:٣٢', '٠١:٠٨', '٠٤:٤٦', '٠٧:٤٥', '٠٩:٠٩']));

    // 2: Latin numerals in Amiri, the rest in the UI face.
    await render(
        'hero_v2_latin_amiri',
        _hero(
            clock: '09:09',
            uiFace: 'UI',
            clockFace: 'Amiri',
            clockBold: true,
            ink: pale,
            faint: faint,
            times: const ['04:57', '06:32', '01:08', '04:46', '07:45', '09:09']));

    // 3: one Arabic family for everything, numerals in its lining figures.
    await render(
        'hero_v3_all_amiri',
        _hero(
            clock: '09:09',
            uiFace: 'Amiri',
            clockFace: 'Amiri',
            clockBold: true,
            ink: pale,
            faint: faint,
            times: const ['04:57', '06:32', '01:08', '04:46', '07:45', '09:09']));
  });
}
