import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/app_icon.dart';
import 'package:baseera/card_share.dart';
import 'package:baseera/widget_now.dart';
import 'package:baseera/clock.dart';
import 'package:baseera/asset_io.dart';
import 'package:baseera/audio.dart';
import 'package:baseera/main.dart';
import 'package:baseera/prayer.dart';
import 'package:baseera/screens/prayer.dart';
import 'package:baseera/screens/settings_view.dart';
import 'package:baseera/screens/qibla.dart';
import 'package:baseera/screens/quran_audio_view.dart';
import 'package:baseera/screens/wird.dart';
import 'package:baseera/wird.dart' as wd;
import 'package:baseera/settings.dart';
import 'package:baseera/hijri_card.dart';
import 'package:baseera/power.dart';
import 'package:baseera/splash.dart';
import 'package:baseera/theme.dart';
import 'package:baseera/widgets.dart';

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
  // A still clock, so a golden never drifts with the wall clock.
  setUp(() => testNow = DateTime(2026, 12, 9, 15, 21, 30));
  tearDown(() => testNow = null);

  testWidgets('لقطات الشاشات', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    qiblaSensors = false;
    audioPlugin = false;
    qiblaTestHeading = 40;
    SharedPreferences.setMockInitialValues({
      'guide-seen': true,
      // A real streak, so the streak card is rendered with numbers and not zeros.
      'prayer-done': jsonEncode(() {
        final now = DateTime.now();
        String dk(DateTime d) => '${d.year}-${d.month}-${d.day}';
        final m = <String, bool>{};
        for (var back = 1; back <= 6; back++) {
          final d = now.subtract(Duration(days: back));
          for (final k in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) {
            if (back == 4 && k == 'isha') continue;
            m['${dk(d)}-$k'] = true;
          }
        }
        for (final k in ['fajr', 'dhuhr']) {
          m['${dk(now)}-$k'] = true;
        }
        return m;
      }()),
    });
    await SettingsStore.load();

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const BaseeraApp());
    await tester.pump(const Duration(milliseconds: 500));
    // The app boots (reads the guide flag) before the prayer screen starts computing,
    // so wait for the home scroll view rather than a fixed delay.
    for (var i = 0; i < 20 && find.byType(SingleChildScrollView).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/1_prayer.png'));

    // Home, scrolled down: the streak card, today's hadith, the ayah of the day.
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -520));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/1b_prayer_cards.png'));
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -520));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/1c_prayer_ayah.png'));
    // The very bottom of home: the last card clears the dock instead of running under it.
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -1200));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/13_home_bottom.png'));
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, 1040));
    await tester.pump(const Duration(milliseconds: 400));

    // Quran: the mushaf page, then the surah list.
    await tester.tap(find.text('القرآن').last);
    for (var i = 0; i < 30 && find.text('المصحف').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/2e_quran_mushaf.png'));
    await tester.tap(find.text('السور').last);
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/2f_quran_list.png'));
    await tester.tap(find.text('الورد اليومي').last);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/2g_quran_wird.png'));

    // The group card, seeded with a group the way the server returns one.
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
    await tester.tap(find.text('السور').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('الورد اليومي').last);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.scrollUntilVisible(find.text('اخرج'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/2h_wird_group.png'));
    wirdTestGroup = null;

    // The recitation tab.
    await tester.tap(find.text('تلاوة').last);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/2i_quran_audio.png'));

    // The same tab with a surah playing, so the player bar is looked at too.
    quranTestPlaying = 2;
    await tester.tap(find.text('المصحف').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('تلاوة').last);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/2j_quran_playing.png'));
    quranTestPlaying = null;

    // Settings: the widget tab.
    await tester.tap(find.text('الإعدادات').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('الويدجت').last);
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/8b_settings_widget.png'));
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -420));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('المزيد').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/8d_widget_style.png'));
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -520));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/8e_widget_fonts.png'));
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -520));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/8f_widget_prayer_card.png'));
    await tester.tap(find.text('معلومات').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(find.text('صدّر نسخة'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/8c_settings_backup.png'));

    for (final entry in {
      '3_azkar': 'الأذكار',
      '4_tools': 'أدوات',
      '5_reminders': 'المنبهات',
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
    // The guide is no longer a tab: it is opened from settings and closes back.
    await tester.tap(find.text('معلومات').first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(find.text('افتح المرشد'), 300, scrollable: find.byType(Scrollable).first);
    // The dock sits over the bottom of the list, so lift the row clear of it before tapping.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -180));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/6e_settings_guide_row.png'));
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

    await tester.tap(find.text('الحديث').last);
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/4e_hadith.png'));
    await tester.tap(find.text('صحيح البخاري').last);
    for (var i = 0; i < 30 && find.text('الكتب').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/4f_hadith_book.png'));
    await tester.tap(find.text('بدء الوحي').last);
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/4g_hadith_list.png'));

    await tester.tap(find.text('القبلة').last);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(() async {
      await precacheImage(
          const AssetImage('assets/kaaba.png'), tester.element(find.byType(MaterialApp)));
    });
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/4h_qibla.png'));

    for (final entry in {'4c_tasbih': 'السبحة', '4d_audio': 'ذكر صوتي'}.entries) {
      await tester.tap(find.text(entry.value).last);
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${entry.key}.png'));
    }
  });
  shapes();
}


/// Each home shape on its own, with a fixed clock so the renders are stable.
void shapes() {
  testWidgets('أشكال الرئيسية', (tester) async {
    await _fonts();
    SharedPreferences.setMockInitialValues({'guide-seen': true});
    await SettingsStore.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final t = themeById('nest');
    final now = DateTime(2026, 12, 9, 1, 20);
    final today = computeDay(30.0444, 31.2357, now, SettingsStore.current);
    final d = ShapeData(
      now: now,
      today: today,
      next: 'fajr',
      nextTime: today.fajr,
      progress: 0.62,
      isDone: (k) => k == 'isha' || k == 'maghrib',
      alertOn: (k) => k != 'sunrise',
      onToggleAlert: (_) {},
      onToggleDone: (_) {},
      onInbox: () {},
      unseen: 0,
      hijri: hijriText(now, withYear: true),
      greg: gregText(now),
      sourceNote: '',
    );

    final shapes = <String, Widget>{
      '2_list': HomeList(d: d, t: t),
      '2b_rail': HomeRail(d: d, t: t),
      '2c_board': HomeBoard(d: d, t: t),
      '2d_split': HomeSplit(d: d, t: t),
    };

    for (final e in shapes.entries) {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Material(
              type: MaterialType.transparency,
              child: DefaultTextStyle(
                style: TextStyle(
                  fontFamily: 'UI',
                  fontFamilyFallback: const ['Amiri'],
                  color: t.text,
                  fontSize: 14,
                ),
                child: AppBackground(
                  t: t,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 60, 16, 40),
                    child: e.value,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}.png'));
    }
  });

  testWidgets('أول تشغيل: المرشد', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    qiblaSensors = false;
    audioPlugin = false;
    SharedPreferences.setMockInitialValues({});
    await SettingsStore.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const BaseeraApp());
    // The guide flag is read after the first frame, so pump until the guide is up.
    for (var i = 0; i < 10 && find.text('المواقيت والأذان').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/7_guide.png'));
  });

  testWidgets('حساب المواقيت: اسم المدينة', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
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
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('المواقيت').last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -120));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/14_settings_city.png'));
  });

  testWidgets('أيقونة التطبيق في الإعدادات', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    qiblaSensors = false;
    audioPlugin = false;
    SharedPreferences.setMockInitialValues({'guide-seen': true});
    await SettingsStore.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const BaseeraApp());
    for (var i = 0; i < 20 && find.byType(Dock).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.descendant(of: find.byType(Dock), matching: find.text('الإعدادات')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 400));
    // Image.asset decodes off the test's fake clock: decode every preview first, then the tiles
    // are real pixels in the golden instead of empty boxes.
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(SettingsView));
      for (final v in appIconVariants) {
        await precacheImage(AssetImage('assets/icons/icon_${v.id}.png'), ctx);
      }
      await precacheImage(
          AssetImage('assets/icons/icon_${autoIconId(DateTime.now())}.png'), ctx);
    });
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/9_settings_icon.png'));
  });

  testWidgets('الإعدادات: التشغيل في الخلفية', (tester) async {
    await _fonts();
    powerTestOk = false;
    addTearDown(() => powerTestOk = null);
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
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('الأذان').last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/19_settings_power.png'));
  });

  testWidgets('الإعدادات: نغمة التأكيد', (tester) async {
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
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('الأذان').last);
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/16_settings_sound.png'));
  });

  testWidgets('ويدجت الصلاة والتلاوة ٤×٢ و٤×٤', (tester) async {
    await _fonts();
    final th = themeById('nest');
    const reciter = 'مشاري راشد العفاسي';
    const surah = 'سورة الكهف';
    Widget frame(Widget child, double w, double h) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'UI'),
          home: Material(
            color: Colors.transparent,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: AppBackground(
                t: th,
                child: Center(child: child),
              ),
            ),
          ),
        );
    Widget widgetAt(double w, double h, {bool big = false}) => frame(
          NowWidgetPreview(
            t: th,
            width: w,
            height: h,
            prayer: 'المغرب',
            countdown: '٠١:٠٩',
            hijri: '١٥ رمضان ١٤٤٦',
            greg: '١٥ مارس ٢٠٢٥',
            place: 'القاهرة',
            reciter: reciter,
            surah: surah,
            big: big,
          ),
          w,
          h,
        );

    tester.view.physicalSize = const Size(1000, 560);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(widgetAt(328, 152));
    await tester.runAsync(() async {
      await precacheImage(const AssetImage('assets/calligraphy_allah.png'),
          tester.element(find.byType(NowWidgetPreview)));
    });
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/17_widget_4x2.png'));

    tester.view.physicalSize = const Size(1000, 1000);
    await tester.pumpWidget(widgetAt(328, 328, big: true));
    await tester.runAsync(() async {
      await precacheImage(const AssetImage('assets/calligraphy_allah.png'),
          tester.element(find.byType(NowWidgetPreview)));
    });
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/18_widget_4x4.png'));
  });

  testWidgets('شيت المشاركة', (tester) async {
    await _fonts();
    final th = themeById('nest');
    final cardKey = GlobalKey();
    tester.view.physicalSize = const Size(1080, 1400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppBackground(
          t: th,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Center(
              child: Builder(
                builder: (ctx) => GestureDetector(
                  onTap: () => showCardShareSheet(
                    ctx,
                    t: th,
                    cardKey: cardKey,
                    text: 'نص للتجربة',
                    name: 'baseera-test',
                    note: 'بصيرة',
                    say: (_) {},
                  ),
                  child: Text('افتح', style: TextStyle(color: th.text)),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/15_share_sheet.png'));
  });

  testWidgets('شاشة الدخول', (tester) async {
    await _fonts();
    final th = themeById('nest');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppBackground(t: th, child: BaseeraSplash(t: th)),
      ),
    ));
    // Image.asset decodes off the fake clock, so decode the logo before the capture.
    await tester.runAsync(() async {
      await precacheImage(const AssetImage('assets/logo.png'), tester.element(find.byType(BaseeraSplash)));
    });
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/10_splash.png'));
  });

  testWidgets('كارت التاريخ الهجري', (tester) async {
    await _fonts();
    final th = themeById('nest');
    tester.view.physicalSize = const Size(1080, 900);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: DefaultTextStyle(
          style: const TextStyle(fontFamily: 'UI', fontFamilyFallback: ['Amiri'], color: Colors.white),
          child: AppBackground(
            t: th,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: HijriDateCard(t: th, now: DateTime(2026, 12, 20)),
            ),
          ),
        ),
      ),
    ));
    await tester.runAsync(() async {
      await precacheImage(const AssetImage('assets/logo_mark.png'), tester.element(find.byType(HijriDateCard)));
    });
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/11_hijri_card.png'));
  });

  testWidgets('كارت التاريخ الهجري على شاشة ضيقة وخط كبير', (tester) async {
    await _fonts();
    final th = themeById('nest');
    // 320dp wide with the system font at 135%: the card must shrink its own text, not clip it.
    tester.view.physicalSize = const Size(880, 900);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI'),
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.35)),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: DefaultTextStyle(
            style: const TextStyle(fontFamily: 'UI', fontFamilyFallback: ['Amiri'], color: Colors.white),
            child: AppBackground(
              t: th,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: HijriDateCard(t: th, now: DateTime(2026, 12, 20)),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.runAsync(() async {
      await precacheImage(const AssetImage('assets/logo_mark.png'), tester.element(find.byType(HijriDateCard)));
    });
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/11b_hijri_card_narrow.png'));
  });

  testWidgets('تحميل التلاوة', (tester) async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    audioPlugin = false;
    quranTestBulk = (done: 37, total: 114);
    SharedPreferences.setMockInitialValues({'guide-seen': true});
    await SettingsStore.load();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const BaseeraApp());
    for (var i = 0; i < 20 && find.byType(Dock).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.descendant(of: find.byType(Dock), matching: find.text('القرآن')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.text('تلاوة').last);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/12_download.png'));
    quranTestBulk = null;
  });
}
