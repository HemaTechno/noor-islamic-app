import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/screens/wird.dart' show WirdView, wirdTestGroup;
import 'package:baseera/theme.dart';
import 'package:baseera/widgets.dart';
import 'package:baseera/wird.dart' as wd;

/// The wird tab as it looks now, at phone size, for the video work to match: one with a few
/// pages marked so the counter shows a real number, and one with a group open.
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

const _tabs = <({String id, String label, String icon})>[
  (id: 'mushaf', label: 'المصحف', icon: 'book'),
  (id: 'list', label: 'السور', icon: 'list'),
  (id: 'wird', label: 'الورد اليومي', icon: 'flame'),
  (id: 'audio', label: 'تلاوة', icon: 'volume'),
];

Widget _shell(AppTheme t, Key k) => Stack(
      children: [
        Positioned.fill(child: WirdView(key: k, t: t)),
        Sidebar(items: _tabs, value: 'wird', onChange: (_) {}, t: t),
      ],
    );

Future<void> _pump(WidgetTester tester, AppTheme t, Key k) async {
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
        fontFamily: 'UI',
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: t.bgTop,
        splashFactory: NoSplash.splashFactory),
    builder: (ctx, c) => Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTextStyle(
        style: TextStyle(
            fontFamily: 'UI', fontFamilyFallback: const ['Amiri'], color: t.text, fontSize: 14),
        child: MediaQuery(
            data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1)), child: c!),
      ),
    ),
    home: AppBackground(t: t, child: Material(color: Colors.transparent, child: _shell(t, k))),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

void main() {
  testWidgets('الورد اليومي', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    tester.view.padding = const FakeViewPadding(top: 66, bottom: 24);
    addTearDown(tester.view.reset);
    final t = themeById('nest');

    // A few pages read today, and a run of days before it, so the counter is a real number.
    SharedPreferences.setMockInitialValues({});
    var w = await wd.loadWird();
    for (var i = 1; i <= 3; i++) {
      w.days[wd.shiftDay(wd.todayKey(), -i)] = 4;
    }
    await wd.saveWird(w);
    w = await wd.addPages(w, 3);

    await _pump(tester, t, const ValueKey('w1'));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/wird_now.png'));

    // The same tab with a group open: its code and its member rows.
    wirdTestGroup = const wd.WardGroup(
      code: 'BSR742',
      name: 'ورد العيلة',
      today: '2026-12-09',
      streak: 5,
      maxMembers: 10,
      limitMin: 5,
      limitMax: 25,
      isOwner: true,
      goal: wd.WardGoal(type: 'khatma', amount: 1, days: 30),
      share: 3,
      shareNote: 'النصيب ثابت للنهاردة.',
      progress: 42,
      daysLeft: 26,
      turnId: 'm2',
      turnName: 'أحمد',
      members: [
        wd.GroupMember(id: 'm1', name: 'أنا', streak: 5, readToday: true),
        wd.GroupMember(id: 'm2', name: 'أحمد', streak: 3, readToday: false),
        wd.GroupMember(id: 'm3', name: 'محمود', streak: 1, readToday: true),
      ],
    );
    await _pump(tester, t, const ValueKey('w2'));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/wird_group_now.png'));
    wirdTestGroup = null;
  });
}
