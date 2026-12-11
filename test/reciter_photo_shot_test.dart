import 'dart:io';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/theme.dart';

/// معاينة بس: نفس طبقة صورة القارئ اللي في كارت التلاوة (الحجم، التوسيط من فوق،
/// التبهيت على الحواف، والشفافية) فوق لون الكارت نفسه، عشان نتأكد بالعين إن الوش
/// مش مقصوص وإن الصورة مقروءة على الخلفية الغامقة.
void main() {
  testWidgets('صورة القارئ في الكارت', (tester) async {
    final t = themeById('dark');
    final f = File('assets/reciters/ar.alafasy.jpg');
    expect(f.existsSync(), isTrue);
    // فك الترميز لازم بره زمن الاختبار الافتراضي، وإلا الصورة مبتترسمش في اللقطة.
    late ui.Image img;
    await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(f.readAsBytesSync());
      img = (await codec.getNextFrame()).image;
    });
    tester.view.physicalSize = const Size(720, 900);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: ColoredBox(
          color: t.bgTop,
          child: Center(
            child: Container(
              width: 300,
              height: 190,
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: -18,
                    top: -18,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (r) => const RadialGradient(
                        center: Alignment(0.05, -0.1),
                        radius: 0.92,
                        colors: [Colors.white, Colors.white70, Colors.transparent],
                        stops: [0.0, 0.62, 1.0],
                      ).createShader(r),
                      child: Opacity(
                        opacity: 0.62,
                        child: RawImage(
                          image: img,
                          width: 186,
                          height: 186,
                          alignment: Alignment.topCenter,
                          fit: BoxFit.cover,
                          color: Colors.white.withValues(alpha: 0.92),
                          colorBlendMode: BlendMode.lighten,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/41_reciter_photo.png'));
  });
}
