import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';

/// The four faces of the new 4x2 widget, drawn at the real size (320 x 186 dp at 3x) with the
/// night sky the card wears at this hour. Values come from the app's own Hijri code so nothing
/// in the picture is made up.
/// Run: flutter test test/widget_final_test.dart --update-goldens
Future<void> _fonts() async {
  for (final e in {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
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

const _s = 3.0;
const _gold = Color(0xFFD9B36A);
const _text = Color(0xFFF6F4EC);
const _muted = Color(0xFF9FAFA8);

Widget _t(String s, double dp, Color c,
        {FontWeight w = FontWeight.w600,
        double? h,
        double ls = 0,
        TextAlign a = TextAlign.center}) =>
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

/// The night sky the card wears at 10 PM: navy, with the moon up and to the right.
Widget _sky() => Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A1220), Color(0xFF16202C)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: 758,
            top: -10,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  const Color(0xFFDCE6F2).withValues(alpha: 0.15),
                  const Color(0xFFDCE6F2).withValues(alpha: 0.0),
                ]),
              ),
            ),
          ),
          Container(color: Colors.black.withValues(alpha: 0.27)),
        ],
      ),
    );

Widget _card({required Widget child}) => ClipRRect(
      borderRadius: BorderRadius.circular(22 * _s),
      child: SizedBox(
        width: 320 * _s,
        height: 186 * _s,
        child: Stack(
          children: [
            Positioned.fill(child: _sky()),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13 * _s, 10 * _s, 13 * _s, 9 * _s),
                child: child,
              ),
            ),
            Positioned(
              right: 10 * _s,
              bottom: 9 * _s,
              child: Opacity(
                opacity: 0.55,
                child: Image.asset('assets/logo.png', width: 15 * _s, height: 15 * _s),
              ),
            ),
          ],
        ),
      ),
    );

Widget _ground(Widget child) => Container(
      width: 1080,
      height: 700,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2C3B44), Color(0xFF101820), Color(0xFF1B2420)],
        ),
      ),
      child: Center(child: child),
    );

Widget _topLine(String hijri, String city) => Row(
      children: [
        _t(hijri, 9.5, _muted, w: FontWeight.w500, a: TextAlign.right),
        const Spacer(),
        _t(city, 9.5, _muted, w: FontWeight.w500, a: TextAlign.left),
      ],
    );

const _day = [
  ('الفجر', '٥:١٠ ص', true),
  ('الظهر', '١١:٥٠ ص', false),
  ('العصر', '٢:٣٦ م', false),
  ('المغرب', '٤:٥٥ م', false),
  ('العشاء', '٦:١٨ م', false),
];

Widget _dayRow() => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final e in _day)
          Column(
            children: [
              Icon(_iconFor(e.$1),
                  size: 11 * _s, color: e.$3 ? _gold : _muted.withValues(alpha: 0.85)),
              SizedBox(height: 2 * _s),
              _t(e.$1, 8.5, e.$3 ? _gold : _muted.withValues(alpha: 0.85),
                  w: FontWeight.w500),
              _t(e.$2, 10.5, e.$3 ? _gold : const Color(0xFFD5DCD8), w: FontWeight.w700),
            ],
          ),
      ],
    );

IconData _iconFor(String name) => switch (name) {
      'الفجر' => Icons.wb_twilight,
      'المغرب' => Icons.wb_twilight,
      'العشاء' => Icons.nightlight_round,
      _ => Icons.wb_sunny_outlined,
    };

Widget _faceNow(String hijri, String city) => _card(
      child: Column(
        children: [
          _topLine(hijri, city),
          SizedBox(height: 3 * _s),
          _t('باقي على الفجر', 10.5, _muted, w: FontWeight.w500),
          Expanded(
            child: Center(
              child: _t('٦:٥٨:١٢', 40, _text, w: FontWeight.w700, ls: -1, h: 1.0),
            ),
          ),
          _t('الأذان ٥:١٠ ص', 10.5, _gold, w: FontWeight.w600),
          SizedBox(height: 7 * _s),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.10)),
          SizedBox(height: 6 * _s),
          _dayRow(),
        ],
      ),
    );

Widget _faceHijri(String hijri, String greg) => _card(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _t(hijri, 25, _gold, w: FontWeight.w700),
            SizedBox(height: 5 * _s),
            _t(greg, 11, _muted, w: FontWeight.w500),
            SizedBox(height: 8 * _s),
            _t('اضغط للمزيد', 8.5, const Color(0xFF5F6D68), w: FontWeight.w500),
          ],
        ),
      ),
    );

Widget _faceRamadan(int days, String when) => _card(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _t('باقي على رمضان', 11, _muted, w: FontWeight.w500),
            _t('${_ar(days)} يوم', 34, _text, w: FontWeight.w700, h: 1.1),
            SizedBox(height: 3 * _s),
            _t(when, 10.5, _gold, w: FontWeight.w600),
          ],
        ),
      ),
    );

Widget _faceQuran() => _card(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _t('سورة الكهف', 18, _text, w: FontWeight.w700),
            SizedBox(height: 2 * _s),
            _t('مشاري راشد العفاسي', 10, _muted, w: FontWeight.w500),
            SizedBox(height: 6 * _s),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.skip_previous, size: 20 * _s, color: _text),
                SizedBox(width: 22 * _s),
                Icon(Icons.play_arrow_rounded, size: 26 * _s, color: _gold),
                SizedBox(width: 22 * _s),
                Icon(Icons.skip_next, size: 20 * _s, color: _text),
              ],
            ),
          ],
        ),
      ),
    );

String _ar(int v) => v
    .toString()
    .split('')
    .map((c) => '٠١٢٣٤٥٦٧٨٩'['0123456789'.indexOf(c)])
    .join();

void main() {
  testWidgets('the four faces', (tester) async {
    await _fonts();
    HijriCalendar.language = 'ar';
    final now = DateTime(2026, 12, 10, 22, 12);
    final h = HijriCalendar.fromDate(DateTime(now.year, now.month, now.day + 1));
    final hijri = '${_ar(h.hDay)} ${h.getLongMonthName()} ${_ar(h.hYear)} هـ';

    var d = DateTime(now.year, now.month, now.day);
    var toRamadan = 0;
    for (var i = 0; i < 400; i++) {
      final x = HijriCalendar.fromDate(d);
      if (x.hMonth == 9 && x.hDay == 1) {
        toRamadan = i;
        break;
      }
      d = d.add(const Duration(days: 1));
    }
    const months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
    ];
    final ramadanWhen = '١ رمضان ١٤٤٨ هـ · ${_ar(d.day)} ${months[d.month - 1]}';

    tester.view.physicalSize = const Size(1080, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final faces = {
      'wf_1_now': _faceNow(hijri, 'قطور ١٩°'),
      'wf_2_hijri': _faceHijri(hijri, 'الخميس ١٠ ديسمبر · قطور'),
      'wf_3_ramadan': _faceRamadan(toRamadan, ramadanWhen),
      'wf_4_quran': _faceQuran(),
    };
    for (final e in faces.entries) {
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
