import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/alarm_doctor.dart';
import 'package:baseera/asset_io.dart';
import 'package:baseera/screens/reminders.dart';
import 'package:baseera/settings.dart';
import 'package:baseera/theme.dart';

Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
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
  setUpAll(() async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
  });
  tearDown(() => alarmTestState = null);

  testWidgets('كارت حالة المنبهات', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await SettingsStore.load();
    final now = DateTime.now();
    alarmTestState = <String, Object?>{
      'exact': true,
      'battery': true,
      'notif': true,
      'fullScreen': true,
      'sdk': 34,
      'brand': 'HUAWEI',
      'armed': jsonEncode({
        'alarms': [
          {'at': now.add(const Duration(hours: 3)).millisecondsSinceEpoch, 'key': 'asr', 'mode': 'clock'},
          {'at': now.add(const Duration(hours: 9)).millisecondsSinceEpoch, 'key': 'maghrib', 'mode': 'exact'},
        ]
      }),
      'iqamaPlan': '{}',
      'islandEveryMin': 0,
    };
    final t = themeById('nest');
    tester.view.physicalSize = const Size(393, 873);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 44);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI', useMaterial3: true, brightness: Brightness.dark),
      home: Scaffold(
        backgroundColor: t.bgBottom,
        body: Directionality(
            textDirection: TextDirection.rtl,
            child: ClipRect(child: RemindersScreen(t: t))),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('صلّح المنبهات'), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/reminders_alarm_card.png'));
  });
}
