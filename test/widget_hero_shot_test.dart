import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The approved widget: no card, no fill. Bare text on the wallpaper, with the ink switching
/// dark/light to whatever is behind it. Rendered over a light and a dark wallpaper.
Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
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
  ('الفجر', '04:57', true),
  ('الشروق', '06:32', false),
  ('الظهر', '01:08', false),
  ('العصر', '04:46', false),
  ('المغرب', '07:45', false),
  ('العشاء', '09:09', false),
];

Widget _hero(Color ink, Color faint) {
  Widget pill(String s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFF4B2BD8),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(s,
            style: const TextStyle(
                fontFamily: 'UI', fontSize: 12.5, height: 1.25, color: Colors.white)),
      );

  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('١٧ أكتوبر ٢٠٢٦',
              style: TextStyle(fontFamily: 'UI', fontSize: 9.5, color: faint, height: 1.2)),
          Container(
              width: 0.8,
              height: 10,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: faint),
          Text('٤ ربيع الآخر ١٤٤٨',
              style: TextStyle(fontFamily: 'UI', fontSize: 9.5, color: faint, height: 1.2)),
        ],
      ),
      const SizedBox(height: 2),
      SizedBox(
        height: 104,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Text('09:09',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    fontFamily: 'UI',
                    fontSize: 64,
                    height: 1,
                    letterSpacing: -2,
                    color: ink.withValues(alpha: 0.62),
                    fontWeight: FontWeight.w700,
                    shadows: [
                      Shadow(
                          color: (ink.computeLuminance() > 0.5 ? Colors.black : Colors.white)
                              .withValues(alpha: 0.30),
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
                            color: (ink.computeLuminance() > 0.5 ? Colors.black : Colors.white)
                                .withValues(alpha: 0.35),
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
          for (final p in _prayers)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.$1,
                    style: TextStyle(fontFamily: 'UI', fontSize: 10, color: faint, height: 1.2)),
                const SizedBox(height: 1),
                p.$3
                    ? pill(p.$2)
                    : Text(p.$2,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                            fontFamily: 'UI',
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
  testWidgets('ودجت الرئيسية — شفافة على خلفيتين', (tester) async {
    await _fonts();
    tester.view.physicalSize = const Size(1080, 660);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    Future<void> render(String name, List<Color> wallpaper, Color ink, Color faint) async {
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'UI', useMaterial3: true),
        home: Material(
          color: Colors.black,
          child: Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            // the wallpaper, only so the render shows what the widget sits on
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: wallpaper),
            ),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
            child: Center(
              child: SizedBox(width: 322, height: 176, child: _hero(ink, faint)),
            ),
          ),
        ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
    }

    await render('hero_wall_light', const [Color(0xFFF2EFE9), Color(0xFFE3DED4)],
        const Color(0xFF17161C), const Color(0xFF4A4658));
    await render('hero_wall_dark', const [Color(0xFF3A3F4E), Color(0xFF1E222C)],
        const Color(0xFFF3ECFA), const Color(0xFFD9CCE6));
  });
}
