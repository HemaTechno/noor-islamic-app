import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The three ways the widget's countdown can be set, drawn at the widget's own size so the
/// choice is made on the real thing and not on a guess. Switching in the app is one attribute:
///   android:fontFamily="@font/tick_digits"        the app's UI font, Arabic-Indic  (today)
///   android:fontFamily="@font/tick_digits_amiri"  Amiri's Arabic-Indic, clearer
///   android:fontFamily="@font/digits_reg"         Latin 0-9
/// Run: flutter test test/countdown_variants_test.dart --update-goldens
Future<void> _fonts() async {
  for (final e in {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'AmiriDigits': ['/tmp/repo2/android/app/src/main/res/font/tick_digits_amiri.ttf'],
    'Digits': ['assets/fonts/DigitsReg.ttf'],
    'MaterialIcons': [
      '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
  }.entries) {
    final loader = FontLoader(e.key);
    for (final path in e.value) {
      final f = File(path);
      if (!f.existsSync()) continue;
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await loader.load();
  }
}

Widget _t(String s, double dp, Color c,
        {FontWeight w = FontWeight.w600,
        double? h,
        double ls = 0,
        bool ltr = false}) =>
    Text(s,
        maxLines: 1,
        textAlign: TextAlign.center,
        textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
        style: TextStyle(
            fontFamily: 'UI',
            fontSize: dp * 3,
            fontWeight: w,
            color: c,
            height: h,
            letterSpacing: ls * 3));

const _text = Color(0xFFF6F4EC);
const _muted = Color(0xFF9FAFA8);

/// One card as the widget draws it, with the countdown in [family] and [digits].
Widget _card(String family, String digits, String title) => Container(
      width: 320 * 3,
      height: 186 * 3,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22 * 3),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF1B5A49), Color(0xFF0C241C)],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _t(title, 9.5, _muted, w: FontWeight.w500),
          Text(digits,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                  fontFamily: family,
                  fontSize: 40 * 3,
                  fontWeight: FontWeight.w700,
                  color: _text)),
          _t('الأذان ٥:١٠ ص', 10.5, const Color(0xFFD9B36A)),
        ],
      ),
    );

void main() {
  testWidgets('the three countdown digit styles', (tester) async {
    await _fonts();
    tester.view.physicalSize = const Size(1080, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final variants = {
      'cv_1_arabic_ui': _card('UI', '٠٢:٤٦:٠٠', 'أرقام التطبيق العربية'),
      'cv_2_arabic_amiri': _card('AmiriDigits', '٠٢:٤٦:٠٠', 'أرقام أميري العربية'),
      'cv_3_latin': _card('UI', '02:46:00', 'أرقام إنجليزي'),
    };
    for (final e in variants.entries) {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.rtl,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'UI'),
          home: Scaffold(
            backgroundColor: const Color(0xFF0B1116),
            body: Center(child: e.value),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 80));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}.png'));
    }
  });
}
