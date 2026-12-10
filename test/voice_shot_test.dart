import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/audio.dart';
import 'package:baseera/mushaf_lines.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/screens/quran.dart';
import 'package:baseera/screens/quran_audio_view.dart';
import 'package:baseera/widgets.dart';
import 'package:baseera/theme.dart';
import 'package:baseera/voice.dart';

Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'AmiriQuran': ['assets/fonts/AmiriQuran.ttf'],
    'Amiri': ['assets/fonts/Amiri.ttf', 'assets/fonts/Amiri-Bold.ttf'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final path in e.value) {
      loader.addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
    }
    await loader.load();
  }
}

Future<void> _boot(WidgetTester tester, AppTheme t) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'UI', useMaterial3: true, brightness: Brightness.dark),
    home: Scaffold(
      backgroundColor: t.bgBottom,
      body: SizedBox(
        width: 1080,
        height: 2400,
        child: FittedBox(
          fit: BoxFit.fill,
          child: SizedBox(
            width: 393,
            height: 873,
            child: Directionality(
                textDirection: TextDirection.rtl,
                child: Mushaf(t: t, startPage: 293, fullscreen: true)),
          ),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    await MushafLines.load();
  });

  setUp(() {
    audioPlugin = false;
    voiceTestWords = null;
    voiceTestError = null;
  });
  tearDown(() {
    voiceTestWords = null;
    voiceTestError = null;
  });

  testWidgets('المايك بيودّي على الصفحة اللي اتقالت', (tester) async {
    SharedPreferences.setMockInitialValues({'mushaf-page': 293});
    final t = themeById('nest');
    await _boot(tester, t);

    expect(find.text('صفحة ٢٩٣'), findsOneWidget);
    voiceTestWords = 'صفحة مية';
    await tester.tap(find.text('قول'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('صفحة ١٠٠'), findsWidgets);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('المايك بيقول بصراحة لما حزمة العربي مش موجودة', (tester) async {
    SharedPreferences.setMockInitialValues({'mushaf-page': 293});
    final t = themeById('nest');
    await _boot(tester, t);

    voiceTestError = 'no_pack';
    await tester.tap(find.text('قول'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('إعدادات الصوت'), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/voice_no_pack.png'));
    await tester.pumpAndSettle();
  });

  testWidgets('شكل شاشة المايك على مقاس تليفون', (tester) async {
    SharedPreferences.setMockInitialValues({'mushaf-page': 293});
    final t = themeById('nest');
    tester.view.physicalSize = const Size(393, 873);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI', useMaterial3: true, brightness: Brightness.dark),
      home: Scaffold(
        backgroundColor: t.bgBottom,
        body: Directionality(
            textDirection: TextDirection.rtl,
            child: Mushaf(t: t, startPage: 293, fullscreen: true)),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    voiceTestError = 'no_pack';
    await tester.tap(find.text('قول'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/voice_sheet_phone.png'));
    await tester.pumpAndSettle();
  });

  testWidgets('المايك في التلاوة', (tester) async {
    SharedPreferences.setMockInitialValues({'quran-reciter': 'mq.husary'});
    final t = themeById('nest');
    tester.view.physicalSize = const Size(393, 873);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          fontFamily: 'UI',
          useMaterial3: true,
          brightness: Brightness.dark,
          splashFactory: NoSplash.splashFactory),
      builder: (ctx, c) => Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
            data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1)),
            child: c!),
      ),
      home: AppBackground(t: t, child: QuranAudioView(t: t)),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    voiceTestError = 'no_pack';
    await tester.tap(find.text('قول'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('شغّل سورة الكهف'), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/voice_sheet_tilawa.png'));
    await tester.pumpAndSettle();
  });

  testWidgets('الكلام اللي مش مفهوم بيقول إيه اللي ينفع يتقال', (tester) async {
    SharedPreferences.setMockInitialValues({'mushaf-page': 293});
    final t = themeById('nest');
    await _boot(tester, t);

    voiceTestWords = 'افتح اليوتيوب';
    await tester.tap(find.text('قول'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('مفهمتش'), findsOneWidget);
    expect(find.text('سورة الكهف · صفحة ٢٩٣ · الجزء ١٠'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
