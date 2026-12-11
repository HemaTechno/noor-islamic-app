import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/icons.dart';
import 'package:baseera/theme.dart';

/// الجولة التانية من تصميمات كارت التلاوة: خمس أفكار مختلفة في التركيب نفسه،
/// مش نفس التصميم والصورة بتتنقل. كل واحدة مرسومة بمقاس تليفون وبصورة العفاسي
/// اللي بنشحنها فعلاً.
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
  testWidgets('الجولة التانية من تصميمات الكارت', (tester) async {
    await _fonts();
    final t = themeById('dark');
    tester.view.physicalSize = const Size(1080, 1200);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    late ui.Image img;
    await tester.runAsync(() async {
      final f = File('assets/reciters/ar.alafasy.jpg');
      expect(f.existsSync(), isTrue);
      final codec = await ui.instantiateImageCodec(f.readAsBytesSync());
      img = (await codec.getNextFrame()).image;
    });

    final base = Color.alphaBlend(t.card, t.bgTop);
    const reciter = 'مشاري راشد العفاسي';

    Widget photo({Alignment align = Alignment.topCenter}) =>
        RawImage(image: img, fit: BoxFit.cover, alignment: align);

    Widget shell(Widget child, {double radius = 26}) => ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Container(
            decoration: BoxDecoration(
              color: base,
              border: Border.all(color: t.glassBorder),
              borderRadius: BorderRadius.circular(radius),
            ),
            child: child,
          ),
        );

    Widget micPill({double size = 12.5}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: t.gold.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: t.gold.withValues(alpha: 0.45)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            AppIcon('mic', size: 14, color: t.gold),
            const SizedBox(width: 5),
            Text('قول',
                style: TextStyle(
                    color: t.gold, fontSize: size, fontWeight: FontWeight.w700)),
          ]),
        );

    Widget chip(String label, bool on) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: on ? t.gold.withValues(alpha: 0.16) : t.glass,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? t.gold.withValues(alpha: 0.55) : t.glassBorder),
          ),
          child: Text(label,
              style: TextStyle(
                  color: on ? t.gold : t.text,
                  fontSize: 12.5,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
        );

    Widget chips() => Align(
          alignment: Alignment.centerRight,
          child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
            chip('المفضلة', false),
            chip('كل السور', true),
          ]),
        );

    // ——— ١. الصورة هي الكارت: ملء كامل، والنص جوّه التعتيم اللي تحت ———
    Widget fullBleed() => ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: SizedBox(
            height: 240,
            child: Stack(
              fit: StackFit.expand,
              children: [
                photo(align: const Alignment(0, -0.62)),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        base.withValues(alpha: 0.0),
                        base.withValues(alpha: 0.62),
                        base.withValues(alpha: 0.98),
                      ],
                      stops: const [0.34, 0.66, 1.0],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('تلاوة القرآن',
                          textAlign: TextAlign.right,
                          style: TextStyle(color: t.muted, fontSize: 11.5)),
                      const SizedBox(height: 3),
                      Text('سورة الكهف',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              color: t.text, fontSize: 23, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Row(children: [
                        micPill(),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(reciter,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: TextStyle(color: t.gold, fontSize: 13)),
                        ),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

    // ——— ٢. شريط طويل بإطار ذهبي رفيع، والنص جنبه ———
    Widget hairline() => shell(
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 104,
                  height: 152,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    border: Border.all(color: t.gold.withValues(alpha: 0.7), width: 1),
                  ),
                  child: photo(align: const Alignment(0, -0.35)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('تلاوة القرآن',
                          textAlign: TextAlign.right,
                          style: TextStyle(color: t.muted, fontSize: 11.5)),
                      const SizedBox(height: 4),
                      Text('سورة الكهف',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              color: t.text, fontSize: 22, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Row(children: [
                        micPill(),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(reciter,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: TextStyle(color: t.gold, fontSize: 12.5)),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      chips(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

    // ——— ٣. سطر مشغّل: صورة دايرة بحلقة ذهبية، اسم السورة كبير، والباقي ورا زرار ———
    Widget playerRow() => shell(
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: t.gold.withValues(alpha: 0.8), width: 1.5),
                      ),
                      child: ClipOval(child: photo(align: const Alignment(0, -0.3))),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('تلاوة القرآن',
                              style: TextStyle(color: t.muted, fontSize: 11)),
                          const SizedBox(height: 2),
                          Text('سورة الكهف',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: t.text, fontSize: 20, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(reciter,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: t.gold, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(height: 1, color: t.glassBorder),
                const SizedBox(height: 10),
                Row(
                  children: [
                    micPill(),
                    const SizedBox(width: 8),
                    chip('كل السور', true),
                    const Spacer(),
                    Text('مؤقت النوم',
                        style: TextStyle(color: t.muted, fontSize: 11.5)),
                    const SizedBox(width: 6),
                    AppIcon('clock', size: 13, color: t.muted),
                  ],
                ),
              ],
            ),
          ),
        );

    // ——— ٤. تحريري: اسم السورة ضخم، والصورة طابع صغير في الركن ———
    Widget editorial() => shell(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('تلاوة القرآن',
                          textAlign: TextAlign.right,
                          style: TextStyle(color: t.muted, fontSize: 11.5)),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 46,
                      height: 46,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        border: Border.all(color: t.gold.withValues(alpha: 0.5), width: 1),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: photo(align: const Alignment(0, -0.3)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('سورة الكهف',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        color: t.text,
                        fontSize: 34,
                        height: 1.25,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(reciter,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.gold, fontSize: 12.5)),
                const SizedBox(height: 12),
                Container(height: 1, color: t.glassBorder),
                const SizedBox(height: 12),
                Row(
                  children: [
                    micPill(),
                    const SizedBox(width: 10),
                    const Spacer(),
                    Text('٦٠ · ٣٠ · ١٥',
                        style: TextStyle(color: t.muted, fontSize: 11.5)),
                    const SizedBox(width: 6),
                    AppIcon('clock', size: 13, color: t.muted),
                  ],
                ),
              ],
            ),
          ),
        );

    // ——— ٥. كارت على كارت: خلفية ناعمة والكارت الأمامي راكب عليها شوية ———
    Widget twoLayer() => SizedBox(
          height: 296,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 20,
                top: 0,
                child: Container(
                  height: 240,
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(t.glass, t.bgTop),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: t.glassBorder),
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 0,
                top: 18,
                child: shell(
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 152,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            photo(align: const Alignment(0, -0.55)),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              height: 44,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [base.withValues(alpha: 0.0), base],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('سورة الكهف',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                    color: t.text,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 8),
                            Row(children: [
                              micPill(),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(reciter,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    style: TextStyle(color: t.gold, fontSize: 12.5)),
                              ),
                            ]),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

    Widget canvas(Widget card) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'UI'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: DefaultTextStyle(
              style: TextStyle(fontFamily: 'UI', color: t.text, fontSize: 14),
              child: Container(
                color: t.bgTop,
                padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
                child: Align(alignment: Alignment.topCenter, child: card),
              ),
            ),
          ),
        );

    final shots = <String, Widget>{
      '51_fullbleed': fullBleed(),
      '52_hairline': hairline(),
      '53_player': playerRow(),
      '54_editorial': editorial(),
      '55_twolayer': twoLayer(),
    };

    for (final e in shots.entries) {
      await tester.pumpWidget(canvas(e.value));
      await tester.pump(const Duration(milliseconds: 250));
      await expectLater(
          find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}.png'));
    }
  });
}
