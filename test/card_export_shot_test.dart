import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/card_share.dart';
import 'package:baseera/clock.dart';
import 'package:baseera/hijri_card.dart';
import 'package:baseera/hijri_carousel.dart';
import 'package:baseera/settings.dart';
import 'package:baseera/theme.dart';

Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'AmiriQuran': ['assets/fonts/AmiriQuran.ttf'],
    'Ruqaa': ['assets/fonts/Ruqaa.ttf'],
    'Amiri': ['assets/fonts/Amiri.ttf'],
    'Roboto': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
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

/// نفس اللي captureCard بيعمله: الكارت، وتحته شريط الهاندل بنفس الدالة.
class _ExportPreview extends StatelessWidget {
  final Widget card;
  final Color bg;
  final double band;
  const _ExportPreview({required this.card, required this.bg, required this.band});

  @override
  Widget build(BuildContext context) {
    // بنقصّ على ارتفاع الكارت بس (زرار «حفظ»/«شارك» مش جزء من الصورة المحفوظة).
    return SizedBox(
      height: kHijriCardH + band,
      child: ClipRect(
        child: ColoredBox(
          color: bg,
          child: Stack(
            children: [
              Positioned(top: 0, left: 0, right: 0, child: card),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: band,
                child: CustomPaint(painter: _BandPainter(band)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BandPainter extends CustomPainter {
  final double band;
  const _BandPainter(this.band);
  @override
  void paint(Canvas canvas, Size size) {
    // الشريط بيترسم بنفس دالة التطبيق، على ارتفاع الكارت + الشريط.
    paintHandle(canvas, Size(size.width, size.height), band);
  }

  @override
  bool shouldRepaint(_BandPainter old) => old.band != band;
}

void main() {
  testWidgets('card export previews', (tester) async {
    await _fonts();
    testNow = DateTime(2026, 12, 9, 15, 21, 30);
    SharedPreferences.setMockInitialValues({});
    await SettingsStore.load();
    final t = themeById(SettingsStore.current.theme);
    tester.view.physicalSize = const Size(720, 1400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    Future<void> shot(Widget card, String name) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          backgroundColor: t.bgTop,
          body: Center(
            child: SizedBox(
              width: 340,
              child: _ExportPreview(card: card, bg: t.card, band: 40),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
    }

    await shot(HijriDateCard(t: t, now: testNow), 'export_hijri');
    await shot(RamadanCard(t: t, now: testNow), 'export_ramadan');
  });
}
