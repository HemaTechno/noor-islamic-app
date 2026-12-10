import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/notifications.dart';
import 'package:baseera/power.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/main.dart';
import 'package:baseera/settings.dart';
import 'package:baseera/screens/adhan_screen.dart';
import 'package:baseera/screens/perm_gate.dart';
import 'package:baseera/clock.dart';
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
      final f = File(path);
      if (!f.existsSync()) continue;
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await loader.load();
  }
}

Future<void> _shot(
  WidgetTester tester, {
  required bool n,
  required bool e,
  required bool p,
  bool? overlay,
  required String file,
}) async {
  notifTestOk = n;
  exactTestOk = e;
  powerTestOk = p;
  overlayTestOk = overlay;
  final t = themeById('dark');
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'UI'),
    home: MediaQuery(
      // A tall phone with a notch and a gesture bar, so the safe area is real in the shot.
      data: const MediaQueryData(
        size: Size(1080, 2400),
        padding: EdgeInsets.only(top: 47, bottom: 34),
        viewPadding: EdgeInsets.only(top: 47, bottom: 34),
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          color: t.bgTop,
          child: PermGate(key: ValueKey(file), t: t, onDone: () {}),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 500));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$file'));
}

void main() {
  testWidgets('البوابة: أول خطوة', (tester) async {
    await _fonts();
    addTearDown(() {
      notifTestOk = null;
      exactTestOk = null;
      powerTestOk = null;
      overlayTestOk = null;
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await _shot(tester, n: false, e: false, p: false, file: '24_perm_gate.png');
    await _shot(tester, n: true, e: false, p: false, file: '24b_perm_gate_2.png');
    await _shot(tester, n: true, e: true, p: false, file: '24c_perm_gate_3.png');
    // الرابعة: الظهور فوق التطبيقات، وليها «بعدين».
    await _shot(
        tester, n: true, e: true, p: true, overlay: false, file: '24d_perm_gate_overlay.png');
  });

  testWidgets('شاشة الأذان', (tester) async {
    // A still clock: the bar's fill is the only thing that could drift between runs.
    testNow = DateTime(2026, 12, 9, 14, 36, 0);
    addTearDown(() => testNow = null);
    await _fonts();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final t = themeById('dark');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AdhanScreen(
          t: t,
          id: 3,
          now: DateTime(2026, 12, 9, 14, 36),
          len: const Duration(seconds: 19),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/26_adhan_screen.png'));
  });

  testWidgets('الإعدادات: الأذكار فوق الشاشة', (tester) async {
    await _fonts();
    SharedPreferences.setMockInitialValues({'guide-seen': true, 'islandOn': true});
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
    await tester.tap(find.text('الأذان').last);
    await tester.pump(const Duration(milliseconds: 400));
    // The adhan section grew (its own level and preview), so the island section sits lower now.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2050));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/27_island_settings.png'));
  });

  testWidgets('الإعدادات: مستوى صوت الأذان', (tester) async {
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
    await tester.tap(find.text('الأذان').last);
    await tester.pump(const Duration(milliseconds: 400));
    // Down to «صوت الأذان»: the level slider, the fade switch and the two buttons.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/29_adhan_volume.png'));
  });

  testWidgets('الصلاة: كارت السنن', (tester) async {
    await _fonts();
    SharedPreferences.setMockInitialValues({'guide-seen': true});
    await SettingsStore.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const BaseeraApp());
    for (var i = 0; i < 20 && find.byType(SingleChildScrollView).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -980));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/28_sunnah.png'));
  });
}
