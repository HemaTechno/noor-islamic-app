import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/main.dart';
import 'package:baseera/settings.dart';
import 'package:baseera/widgets.dart';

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
      final f = File(path);
      if (!f.existsSync()) continue;
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await loader.load();
  }
}

void main() {
  for (final tab in ['المظهر', 'الويدجت', 'الأذان', 'المواقيت', 'الأذكار', 'التشغيل']) {
    testWidgets('settings tab $tab', (tester) async {
      await _fonts();
      SharedPreferences.setMockInitialValues({'guide-seen': true});
      await SettingsStore.load();
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const BaseeraApp());
      for (var i = 0; i < 20 && find.text('الإعدادات').evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.tap(find.text('الإعدادات').last);
      await tester.pump(const Duration(milliseconds: 400));
      // التاب بتاع الإعدادات نفسه، مش تاب التطبيق السفلي اللي بنفس الاسم.
      await tester.tap(find.descendant(
        of: find.byType(Sidebar),
        matching: find.text(tab),
      ));
      await tester.pump(const Duration(milliseconds: 500));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/tab_$tab.png'),
      );
      if (tab == 'الأذكار' || tab == 'التشغيل') {
        // آخر الصفحة: لازم الشريط السفلي ما يغطّيش آخر عنصر.
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
        await tester.pump(const Duration(milliseconds: 500));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/tab_${tab}_end.png'),
        );
      }
    });
  }
}
