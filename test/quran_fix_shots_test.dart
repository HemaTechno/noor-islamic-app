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
import 'package:baseera/reciter_picker.dart';
import 'package:baseera/screens/quran_audio_view.dart';
import 'package:baseera/theme.dart';
import 'package:baseera/widgets.dart';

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

void main() {
  setUp(() {
    audioPlugin = false;
  });

  testWidgets('سورة الكهف تبدأ في نص الصفحة واسمها مكتوب', (tester) async {
    SharedPreferences.setMockInitialValues({'mushaf-page': 293});
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    await MushafLines.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);

    final dark = themeById('nest');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI', useMaterial3: true, brightness: Brightness.dark),
      home: Scaffold(
        backgroundColor: dark.bgBottom,
        body: SizedBox(
          width: 1080,
          height: 2400,
          child: FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(
              width: 393,
              height: 873,
              child: Mushaf(t: dark, startPage: 293, fullscreen: true),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
        find.byType(Scaffold), matchesGoldenFile('goldens/mq_band_293_dark.png'));
  });

  testWidgets('شريط المشغل زجاجي والعداد شغال', (tester) async {
    SharedPreferences.setMockInitialValues({'quran-reciter': 'ar.abdulbasitmurattal'});
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    await MushafLines.load();
    quranTestPlaying = 18;
    addTearDown(() => quranTestPlaying = null);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);

    final dark = themeById('nest');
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
      home: AppBackground(t: dark, child: QuranAudioView(t: dark)),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/quran_bar_glass.png'));
  });

  testWidgets('كل شيخ وله صورته في شاشة الاختيار', (tester) async {
    await _fonts();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);
    final dark = themeById('nest');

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
      home: Scaffold(
        backgroundColor: dark.bgTop,
        body: Builder(
          builder: (ctx) => Center(
            child: TextButton(
              onPressed: () => showReciterPicker(ctx, dark, 'mq.maher'),
              child: const Text('اختر الشيخ'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('اختر الشيخ'));
    await tester.pump(const Duration(milliseconds: 400));
    // الصور بتتحوّل في زمن حقيقي، والـfake async مش بيخليه يحصل: بنسيب بره الزمن الوهمي
    // لحظة عشان الـdecode يخلص، وبعدها نصوّر.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/reciter_picker_faces.png'));
  });

  testWidgets('تكبير وتصغير خط المصحف', (tester) async {
    SharedPreferences.setMockInitialValues({'mushaf-page': 293});
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    await MushafLines.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding.zero;
    addTearDown(tester.view.reset);

    final dark = themeById('nest');
    const sizes = [[18.0, 'small'], [26.0, 'default'], [40.0, 'big']];
    for (final entry in sizes) {
      SharedPreferences.setMockInitialValues(
          {'mushaf-page': 293, 'mushaf-size': entry[0]});
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'UI', useMaterial3: true, brightness: Brightness.dark),
        home: Scaffold(
          backgroundColor: dark.bgBottom,
          body: SizedBox(
            width: 1080,
            height: 2400,
            child: FittedBox(
              fit: BoxFit.fill,
              child: SizedBox(
                width: 393,
                height: 873,
                child: Mushaf(key: ValueKey(entry[1]), t: dark, startPage: 293, fullscreen: true),
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(Scaffold),
          matchesGoldenFile('goldens/mq_zoom_${entry[1]}.png'));
    }
  });
}
