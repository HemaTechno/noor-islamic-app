import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/mushaf_lines.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/screens/player_designs.dart';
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

Future<void> _shot(WidgetTester tester, String name, Widget child, AppTheme t) async {
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
        fontFamily: 'UI',
        useMaterial3: true,
        brightness: t.light ? Brightness.light : Brightness.dark,
        scaffoldBackgroundColor: t.bgTop,
        splashFactory: NoSplash.splashFactory),
    builder: (ctx, c) => Directionality(
      textDirection: TextDirection.rtl,
      child: MediaQuery(
          data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1)), child: c!),
    ),
    home: Scaffold(body: child),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  testWidgets('اتجاهات المشغل', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final t = themeById('nest');
    final s = Quran.surahs[66]; // الملك
    final d = PlayerData(
      surahName: 'سورة الملك',
      reciterName: 'مشاري راشد العفاسي',
      ayahText: s.ayahs[0].replaceAll('\ufeff', '').trim(),
      ayahIndex: 1,
      ayahCount: s.ayahs.length,
      wordIndex: 3,
      progress: 0.34,
      elapsed: '00:14',
      remaining: '-01:52',
    );
    // The printed page the first ayah of Al-Mulk sits on.
    var pageNo = 0;
    for (var i = 1; i < MushafLines.pages.length; i++) {
      final hit = MushafLines.pages[i]
          .any((l) => l.f.any((f) => f.surah == 67 && f.ayah == 1));
      if (hit) {
        pageNo = i;
        break;
      }
    }
    final page = MushafLines.of(pageNo);
    final dA = PlayerData(
      surahName: d.surahName,
      reciterName: d.reciterName,
      ayahText: d.ayahText,
      ayahIndex: d.ayahIndex,
      ayahCount: d.ayahCount,
      wordIndex: d.wordIndex,
      progress: d.progress,
      elapsed: d.elapsed,
      remaining: d.remaining,
      page: page,
      pageNumber: pageNo,
      highlightSurah: 67,
    );
    await _shot(tester, 'pd_a_page', PlayerDesignPage(t: t, d: dA), t);
    await _shot(tester, 'pd_b_cover', PlayerDesignCover(t: t, d: d), t);
    await _shot(tester, 'pd_c_immersive', PlayerDesignImmersive(t: t, d: d), t);
    await _shot(tester, 'pd_c_bottom',
        PlayerDesignImmersive(t: t, d: d, controlsAtBottom: true), t);
  });
}
