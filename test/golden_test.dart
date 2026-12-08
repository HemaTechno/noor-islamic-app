import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/main.dart';
import 'package:baseera/settings.dart';

/// Renders every tab to a PNG at phone size so the design can be looked at before
/// anything is built or sent. Run: flutter test test/golden_test.dart --update-goldens
Future<void> _fonts() async {
  // The app's own fonts, the same ones the old build ships: IBM Plex Sans Arabic
  // (regular + semibold), Amiri Quran, Aref Ruqaa, Amiri.
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'AmiriQuran': ['assets/fonts/AmiriQuran.ttf'],
    'Ruqaa': ['assets/fonts/Ruqaa.ttf'],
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
  testWidgets('لقطات الشاشات', (tester) async {
    await _fonts();
    SharedPreferences.setMockInitialValues({'guide-seen': true});
    await SettingsStore.load();

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const BaseeraApp());
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/1_prayer.png'));

    for (final entry in {
      '3_azkar': 'الأذكار',
      '4_tools': 'أدوات',
      '5_reminders': 'المنبهات',
      '7_guide': 'مرشد',
    }.entries) {
      await tester.tap(find.text(entry.value).last);
      await tester.pump(const Duration(milliseconds: 500));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${entry.key}.png'));
    }

    // The tools bar, one sub-tool at a time.
    await tester.tap(find.text('أدوات').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('الصلاة').last);
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/4b_salawat.png'));

    // Settings: the four tabs.
    await tester.tap(find.text('الإعدادات').last);
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/6_settings_look.png'));
    for (final entry in {
      '6b_settings_alerts': 'الأذان',
      '6c_settings_times': 'المواقيت',
      '6d_settings_more': 'معلومات',
    }.entries) {
      await tester.tap(find.text(entry.value).first);
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${entry.key}.png'));
    }

    // Azkar: the grid, then one category opened.
    await tester.tap(find.text('الأذكار').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('أذكار الصباح والمساء').last);
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/3b_azkar_cat.png'));

    await tester.tap(find.text('أدوات').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('الصلاة').last);
    await tester.pump(const Duration(milliseconds: 400));

    for (final entry in {'4c_tasbih': 'السبحة', '4d_audio': 'ذكر صوتي'}.entries) {
      await tester.tap(find.text(entry.value).last);
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${entry.key}.png'));
    }
  });
}
