import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/theme.dart';
import 'package:baseera/tilawa_card.dart';

/// أربع معالجات لكارت التلاوة، مرسومة بالودجت الحقيقي اللي في التطبيق
/// (`TilawaCard`) وبصورة القارئ الحقيقية اللي بنشحنها، بمقاس تليفون.
Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'Amiri': ['assets/fonts/Amiri.ttf'],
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
  testWidgets('تصميمات كارت التلاوة', (tester) async {
    await _fonts();
    final t = themeById('dark');
    // مقاس تليفون حقيقي، ومفيش طول زيادة تحت الكارت عشان الصورة تبان قريبة.
    tester.view.physicalSize = const Size(1080, 1200);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    // الصورة الحقيقية للقارئ، مفكوكة الترميز عشان ترسم في الاختبار.
    late ui.Image img;
    await tester.runAsync(() async {
      final f = File('assets/reciters/ar.alafasy.jpg');
      expect(f.existsSync(), isTrue, reason: 'صورة القارئ لازم تكون موجودة');
      final codec = await ui.instantiateImageCodec(f.readAsBytesSync());
      img = (await codec.getNextFrame()).image;
    });

    Widget shot(TilawaCardStyle style, BoxFit fit, Alignment align) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'UI'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: DefaultTextStyle(
              // الخط لازم يتحمّل من فوق، وإلا الاختبار بيرسم مربعات بدل الحروف.
              style: TextStyle(fontFamily: 'UI', color: t.text, fontSize: 14),
              child: Container(
                color: t.bgTop,
                padding: const EdgeInsets.fromLTRB(16, 60, 16, 16),
                // الكارت بياخد طول محتواه بالظبط (Align بيخفّف القيود)،
                // من غير ده الكارت بيتمدد لطول الشاشة.
                child: Align(
                  alignment: Alignment.topCenter,
                  child: TilawaCard(
                    t: t,
                    style: style,
                    photo: RawImage(image: img, fit: fit, alignment: align),
                  ),
                ),
              ),
            ),
          ),
        );

    // (أ) شريط عريض فوق الكلام — الوش في نص الشريط من فوق.
    await tester.pumpWidget(shot(TilawaCardStyle.banner, BoxFit.cover, const Alignment(0, -0.45)));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/43_tilawa_banner.png'));

    // (ب) صورة كبيرة جنب الكلام.
    await tester.pumpWidget(shot(TilawaCardStyle.portrait, BoxFit.cover, Alignment.topCenter));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/43_tilawa_portrait.png'));

    // (ج) الصورة خلفية باهتة ورا الكلام (اللي في التطبيق دلوقتي).
    await tester.pumpWidget(shot(TilawaCardStyle.backdrop, BoxFit.cover, const Alignment(-0.55, -0.45)));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/43_tilawa_backdrop.png'));

    // (د) صورة دايرة صغيرة في سطر العنوان.
    await tester.pumpWidget(shot(TilawaCardStyle.round, BoxFit.cover, Alignment.topCenter));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/43_tilawa_round.png'));
  });
}
