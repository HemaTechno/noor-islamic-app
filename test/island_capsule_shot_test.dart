import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/theme.dart';

/// معاينة تصميم الكبسولة (الجزيرة) بنفس أرقام الكود الأصلي: حشو 14/7، استدارة 22،
/// لون #E61A231E، حدود #59D9B36A بسماكة 1، ونص 13sp. دي معاينة للشكل مش لقطة من
/// الجهاز — الكبسولة الحقيقية نافذة نظام فوق التطبيقات مش ودجت فلاتر.
Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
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
  testWidgets('شكل كبسولة الجزيرة', (tester) async {
    await _fonts();
    final t = themeById('dark');
    final dpr = 2.75;
    tester.view.physicalSize = const Size(1080, 1500);
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);

    late ui.Image photo;
    await tester.runAsync(() async {
      final f = File('assets/reciters/ar.alafasy.jpg');
      final codec = await ui.instantiateImageCodec(f.readAsBytesSync());
      photo = (await codec.getNextFrame()).image;
    });

    Widget pill(String name, String time) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xE61A231E),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0x59D9B36A)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name,
                  style: const TextStyle(fontFamily: 'UI', color: Color(0xFFF6F4EC), fontSize: 13)),
              const SizedBox(width: 8),
              Text(time,
                  style: const TextStyle(
                      fontFamily: 'UI',
                      color: Color(0xFFD9B36A),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      )),
            ],
          ),
        );

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // خلفية صورة عشان نختبر التباين على حاجة مش غامقة زي التطبيق.
            RawImage(image: photo, fit: BoxFit.cover),
            Container(color: Colors.black.withValues(alpha: 0.45)),
            Positioned(
              top: 10,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  Center(child: pill('العصر', '٢:٤٧')),
                  const SizedBox(height: 14),
                  Center(child: pill('إقامة المغرب', '٠:١٢')),
                  const SizedBox(height: 14),
                  Center(child: pill('الفجر', 'دلوقتي')),
                  const SizedBox(height: 14),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: t.card,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Text('على خلفية التطبيق الغامقة',
                          style: TextStyle(fontFamily: 'UI', color: t.text, fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/42_island_capsule.png'));
  });
}
