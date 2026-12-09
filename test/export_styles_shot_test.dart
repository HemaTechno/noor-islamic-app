import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/export/export_styles.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/theme.dart';

Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'AmiriQuran': ['assets/fonts/AmiriQuran.ttf'],
    'Ruqaa': ['assets/fonts/Ruqaa.ttf'],
    'Amiri': ['assets/fonts/Amiri.ttf'],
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
  testWidgets('أربع اتجاهات لكليب التصدير', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    final t = themeById('nest');
    final s = Quran.surahs[66]; // الملك
    final words = s.ayahs[2].replaceAll('\ufeff', '').trim().split(RegExp(r'\s+'));

    Future<void> shot(FrameStyle style, String name) async {
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'UI', useMaterial3: true, brightness: Brightness.dark),
        builder: (ctx, c) => Directionality(
          textDirection: TextDirection.rtl,
          child: DefaultTextStyle(
            style: TextStyle(fontFamily: 'UI', fontFamilyFallback: const ['Amiri'], color: t.text),
            child: MediaQuery(
                data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1)),
                child: c!),
          ),
        ),
        home: ExportFrame(
          t: t,
          style: style,
          surahName: 'سورة الملك',
          reciterName: 'مشاري راشد العفاسي',
          words: words,
          progress: 0.18,
          elapsed: '00:52',
          avatarAsset: 'assets/reciters/ar.alafasy.jpg',
        ),
      ));
      await tester.runAsync(() async {
        for (final e in tester.allElements) {
          final w = e.widget;
          if (w is Image) {
            await precacheImage(w.image, e);
          }
        }
      });
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(find.byType(ExportFrame), matchesGoldenFile('goldens/$name.png'));
    }

    await shot(FrameStyle.photo, 'fx_1_photo');
    await shot(FrameStyle.pattern, 'fx_2_pattern');
    await shot(FrameStyle.calligraphy, 'fx_3_calli');
    await shot(FrameStyle.mushaf, 'fx_4_mushaf');
    await shot(FrameStyle.plain, 'fx_5_plain');
  });
}
