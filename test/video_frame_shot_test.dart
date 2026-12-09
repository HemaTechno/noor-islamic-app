import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/export/video_frame.dart';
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
  testWidgets('إطار الفيديو ١٠٨٠×١٩٢٠', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final t = themeById('nest');
    final s = Quran.surahs[66]; // الملك
    final words = s.ayahs[2].replaceAll('\ufeff', '').trim().split(RegExp(r'\s+'));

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
      home: VideoFrame(
        t: t,
        surahName: 'سورة الملك',
        reciterName: 'مشاري راشد العفاسي',
        words: words,
        activeWord: 3,
        ayahNumber: 3,
        ayahCount: 30,
        progress: 0.18,
        remaining: '-05:24',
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
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/vx_frame.png'));
  });
}
