import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/icons.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/screens/mini_player.dart';
import 'package:baseera/screens/player_designs.dart';
import 'package:baseera/screens/quran.dart';
import 'package:baseera/theme.dart';
import 'package:baseera/widgets.dart';

Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'AmiriQuran': ['assets/fonts/AmiriQuran.ttf'],
    'Ruqaa': ['assets/fonts/Ruqaa.ttf'],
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

const _quranTabs = <({String id, String label, String icon})>[
  (id: 'mushaf', label: 'المصحف', icon: 'book'),
  (id: 'list', label: 'السور', icon: 'list'),
  (id: 'wird', label: 'الورد اليومي', icon: 'flame'),
  (id: 'audio', label: 'تلاوة', icon: 'volume'),
];

const _dockTabs = <({String id, String label, String icon})>[
  (id: 'prayer', label: 'الصلوات', icon: 'mosque'),
  (id: 'quran', label: 'القرآن', icon: 'book'),
  (id: 'azkar', label: 'الأذكار', icon: 'heart'),
  (id: 'tools', label: 'أدوات', icon: 'compass'),
  (id: 'reminders', label: 'المنبهات', icon: 'bell'),
  (id: 'settings', label: 'الإعدادات', icon: 'settings'),
];

Future<void> _shot(WidgetTester tester, String name, Widget child, AppTheme t,
    {Future<void> Function()? after}) async {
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
      child: DefaultTextStyle(
        style: TextStyle(fontFamily: 'UI', fontFamilyFallback: const ['Amiri'], color: t.text, fontSize: 14),
        child: MediaQuery(
            data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1)), child: c!),
      ),
    ),
    home: AppBackground(t: t, child: child),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  if (after != null) {
    await after();
    await tester.pump(const Duration(milliseconds: 200));
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  testWidgets('المشغل الصغير جوه صفحة السور', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    tester.view.padding = const FakeViewPadding(top: 66, bottom: 24);
    addTearDown(tester.view.reset);
    final t = themeById('nest');
    final s = Quran.surahs[66]; // الملك
    final base = PlayerData(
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
    final idle = PlayerData(
      surahName: base.surahName,
      reciterName: base.reciterName,
      ayahText: base.ayahText,
      ayahIndex: base.ayahIndex,
      ayahCount: base.ayahCount,
      wordIndex: base.wordIndex,
      progress: 0,
      elapsed: '00:00',
      remaining: '-02:06',
    );

    Widget page(PlayerData d, bool playing, [double topExtra = 0]) {
      final bottom = 24 / 2.75;
      return Stack(
        children: [
          Positioned.fill(child: SurahList(t: t, extraBottom: 240, extraTop: topExtra)),
          Sidebar(items: _quranTabs, value: 'list', onChange: (_) {}, t: t),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Container(
                height: ds.bar + 30 + bottom,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [t.bgBottom.withValues(alpha: 0), t.bgBottom],
                    stops: const [0, 0.62],
                  ),
                ),
              ),
            ),
          ),
          // a solid floor under the bar and the dock, so the gap between them shows the
          // page colour and not a strip of the list behind
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: ((bottom + 4) < 12 ? 12 : bottom + 4) + ds.bar + 10,
              color: t.bgBottom,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: ((bottom + 4) < 12 ? 12 : bottom + 4) + ds.bar + 10,
            child: MiniPlayer(t: t, d: d, playing: playing),
          ),
          Dock(items: _dockTabs, index: 1, t: t, onTap: (_) {}),
        ],
      );
    }

    Future<void> pumpPage(PlayerData d, bool playing, double topExtra) async {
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
          child: DefaultTextStyle(
            style: TextStyle(
                fontFamily: 'UI', fontFamilyFallback: const ['Amiri'], color: t.text, fontSize: 14),
            child: MediaQuery(
                data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1)), child: c!),
          ),
        ),
        home: AppBackground(t: t, child: page(d, playing, topExtra)),
      ));
      await tester.pump(const Duration(milliseconds: 300));
    }

    // The band between the tabs and the bar has to hold a whole number of rows plus one
    // gap, otherwise a surah is left sliced. Nudge the list's top room until it does.
    Future<double> fitTop(PlayerData d, bool playing) async {
      await pumpPage(d, playing, 0);
      final barTop = tester.getRect(find.byType(MiniPlayer)).top;
      final title = tester.getRect(find.text('القرآن الكريم'));
      final rows = find.descendant(of: find.byType(SurahList), matching: find.byType(Glass));
      final rects = [for (final e in rows.evaluate()) tester.getRect(find.byWidget(e.widget))];
      final rowH = rects[0].height;
      final pitch = rects[1].top - rects[0].top;
      const topEdge = 96.0; // the tabs pill's bottom edge
      for (var x = 0.0; x < pitch; x += 0.5) {
        final start = rects[0].top + x;
        var ok = true;
        for (var y = start; y < barTop; y += pitch) {
          if (y < topEdge || y + rowH > barTop - 6) {
            ok = false;
            break;
          }
        }
        if (ok && title.top >= topEdge && title.bottom <= barTop) return x;
      }
      return 0;
    }

    final idleTop = await fitTop(idle, false);
    await _shot(tester, 'mp_idle', page(idle, false, idleTop), t);
    final playTop = await fitTop(base, true);
    await _shot(tester, 'mp_playing', page(base, true, playTop), t);
  });
}
