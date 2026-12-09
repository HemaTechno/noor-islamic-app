import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/screens/mini_player.dart';
import 'package:baseera/screens/player_designs.dart';
import 'package:baseera/screens/quran.dart';
import 'package:baseera/export/export_styles.dart';
import 'package:baseera/screens/video_export_sheet.dart';
import 'package:baseera/theme.dart';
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

void main() {
  testWidgets('شيت حفظ الفيديو فوق صفحة السور', (tester) async {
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
    final bottom = 24 / 2.75;

    Widget page() => Stack(
          children: [
            Positioned.fill(child: SurahList(t: t, extraBottom: 240, extraTop: 4)),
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
              child: MiniPlayer(t: t, d: d, playing: true),
            ),
            Dock(items: _dockTabs, index: 1, t: t, onTap: (_) {}),
            // سكاف المودال
            Positioned.fill(
              child: IgnorePointer(
                child: Container(color: Colors.black.withValues(alpha: 0.55)),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: VideoExportSheet(
                t: t,
                surahName: 'الملك',
                reciterName: 'مشاري راشد العفاسي',
                ayahCount: s.ayahs.length,
                from: 3,
                to: 7,
                secondsOf: (i) => 2.2 + s.ayahs[i - 1].length / 13.0,
                style: FrameStyle.pattern,
                avatarAsset: 'assets/reciters/ar.alafasy.jpg',
                onExport: (a, b) {},
                onClose: () {},
              ),
            ),
          ],
        );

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
              fontFamily: 'UI',
              fontFamilyFallback: const ['Amiri'],
              color: t.text,
              fontSize: 14),
          child: MediaQuery(
              data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1)),
              child: c!),
        ),
      ),
      home: AppBackground(t: t, child: page()),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/vx_sheet.png'));
  });
}
