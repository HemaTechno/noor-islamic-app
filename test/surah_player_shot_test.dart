import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/audio.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/screens/surah_player.dart';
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
  testWidgets('مشغل السورة: الشاشة', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    audioPlugin = false;
    SharedPreferences.setMockInitialValues({});
    await Quran.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final t = themeById('nest');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          fontFamily: 'UI',
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: t.bgTop,
          splashFactory: NoSplash.splashFactory),
      builder: (ctx, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
            data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1)),
            child: child!),
      ),
      home: SurahPlayerScreen(t: t, surah: 112, reciterId: 'ar.alafasy'),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/sp_player.png'));
  });

  testWidgets('مشغل السورة: آية طويلة', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    audioPlugin = false;
    SharedPreferences.setMockInitialValues({});
    await Quran.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final t = themeById('nest');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          fontFamily: 'UI',
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: t.bgTop,
          splashFactory: NoSplash.splashFactory),
      builder: (ctx, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
            data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1)),
            child: child!),
      ),
      home: SurahPlayerScreen(t: t, surah: 4, reciterId: 'ar.alafasy'),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/sp_player_long.png'));
  });
}
