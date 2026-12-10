import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Redesign of the 4x2 widget he actually has on his screen (320 x 186 dp), drawn at 3x.
/// Same information as the old one: date, next prayer, the day's five times, the logo.
/// Run: flutter test test/widget_concepts_test.dart --update-goldens
Future<void> _fonts() async {
  for (final e in {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'Ruqaa': ['assets/fonts/Ruqaa.ttf'],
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

const _s = 3.0; // 1 dp = 3 px
const _gold = Color(0xFFD9B36A);
const _text = Color(0xFFF6F4EC);
const _muted = Color(0xFF98A29D);
const _green = Color(0xFF3FA98C);

Widget _t(String s, double dp, Color c,
        {FontWeight w = FontWeight.w700,
        double? h,
        double ls = 0,
        TextAlign a = TextAlign.right}) =>
    Text(s,
        textAlign: a,
        maxLines: 1,
        textDirection: TextDirection.rtl,
        style: TextStyle(
            fontFamily: 'UI',
            fontSize: dp * _s,
            fontWeight: w,
            color: c,
            height: h,
            letterSpacing: ls * _s));

const _day = [
  ('الفجر', '٥:١٠ ص', true),
  ('الظهر', '١١:٥٠ ص', false),
  ('العصر', '٢:٣٦ م', false),
  ('المغرب', '٤:٥٥ م', false),
  ('العشاء', '٦:١٨ م', false),
];

Widget _ground(Widget child) => Container(
      width: 1080,
      height: 760,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A3B33), Color(0xFF10171B), Color(0xFF1D2620)],
        ),
      ),
      child: Center(child: child),
    );

/// The card: 320 x 186 dp, the size of the 4x2 he has now.
Widget _card({required Widget child}) => Container(
      width: 320 * _s,
      height: 186 * _s,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22 * _s),
        gradient: RadialGradient(
          center: const Alignment(0.95, -1.0),
          radius: 1.3,
          colors: [_green.withValues(alpha: 0.20), const Color(0xFF111A1E), const Color(0xFF0C1215)],
          stops: const [0.0, 0.45, 1.0],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10), width: 2),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.55), blurRadius: 40, offset: const Offset(0, 12)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.fromLTRB(14 * _s, 12 * _s, 14 * _s, 12 * _s),
      child: child,
    );

Widget _logo() => Image.asset('assets/logo_mark.png', width: 19 * _s, height: 19 * _s,
    fit: BoxFit.contain, filterQuality: FilterQuality.high);

Widget _topLine() => Row(
      children: [
        _t('الخميس ١٠ ديسمبر · ٢ رجب', 11, _muted, w: FontWeight.w500),
        const Spacer(),
        _t('قطور ١٩°', 11, _muted, w: FontWeight.w500),
      ],
    );

Widget _dayRow() => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final e in _day)
          Column(
            children: [
              _t(e.$1, 9.5, e.$3 ? _gold : _muted, w: FontWeight.w500, a: TextAlign.center),
              SizedBox(height: 3 * _s),
              _t(e.$2, e.$3 ? 15 : 14, e.$3 ? _text : _muted.withValues(alpha: 0.9),
                  w: FontWeight.w700, a: TextAlign.center),
            ],
          ),
      ],
    );

/// 1) الهادية: the next prayer and its time on one line, the countdown under it, the day at the bottom.
Widget _quiet() => _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _topLine(),
          SizedBox(height: 10 * _s),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              _t('الفجر', 15, _gold, h: 1.0),
              SizedBox(width: 8 * _s),
              _t('٥:١٠ ص', 30, _text, h: 1.0, ls: -0.5),
            ],
          ),
          SizedBox(height: 3 * _s),
          _t('باقي ٧ ساعات و٥ دقايق', 11.5, _muted, w: FontWeight.w400),
          const Spacer(),
          Container(height: 1.5, color: Colors.white.withValues(alpha: 0.08)),
          SizedBox(height: 9 * _s),
          _dayRow(),
        ],
      ),
    );

/// 2) الرقم: the countdown is the hero, the prayer name small above it.
Widget _big() => _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _topLine(),
          SizedBox(height: 8 * _s),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _t('باقي على الفجر', 10.5, _muted, w: FontWeight.w400),
                  _t('٧:٠٥', 40, _text, h: 1.0, ls: -1),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _t('الأذان', 10.5, _muted, w: FontWeight.w400),
                  _t('٥:١٠ ص', 17, _gold, h: 1.15),
                ],
              ),
            ],
          ),
          const Spacer(),
          Container(height: 1.5, color: Colors.white.withValues(alpha: 0.08)),
          SizedBox(height: 9 * _s),
          _dayRow(),
        ],
      ),
    );

/// 3) الشريط: the day's times are the biggest thing, the next one lit.
Widget _strip() => _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _topLine(),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final e in _day)
                Column(
                  children: [
                    _t(e.$1, 10.5, e.$3 ? _gold : _muted, w: FontWeight.w600, a: TextAlign.center),
                    SizedBox(height: 4 * _s),
                    _t(e.$2, e.$3 ? 19 : 17, e.$3 ? _text : _muted.withValues(alpha: 0.9),
                        w: FontWeight.w700, a: TextAlign.center),
                  ],
                ),
            ],
          ),
          const Spacer(),
          Container(height: 1.5, color: Colors.white.withValues(alpha: 0.08)),
          SizedBox(height: 8 * _s),
          Row(
            children: [
              _t('الفجر ٥:١٠ ص', 11.5, _gold, w: FontWeight.w600),
              const Spacer(),
              _t('باقي ٧ ساعات و٥ دقايق', 11.5, _muted, w: FontWeight.w400),
            ],
          ),
        ],
      ),
    );

void main() {
  testWidgets('widget concepts', (tester) async {
    await _fonts();
    tester.view.physicalSize = const Size(1080, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final e in {'w1_quiet': _quiet(), 'w2_big': _big(), 'w3_strip': _strip()}.entries) {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.rtl,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'UI'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(backgroundColor: const Color(0xFF0B1116), body: _ground(e.value)),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 80));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}.png'));
    }
  });
}
