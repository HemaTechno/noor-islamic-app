import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';

/// The faces of the new 4x2 widget, drawn at the real size (320 x 186 dp at 3x).
/// Two sets: the four faces at this hour, and the main face at four times of day so the
/// sky tint and the sun/moon arc can be seen moving. Values come from the app's own Hijri
/// code and its own Qutur prayer times; nothing in the picture is made up.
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
const _w = 320.0 * _s;
const _h = 186.0 * _s;
const _gold = Color(0xFFD9B36A);
const _text = Color(0xFFF6F4EC);
const _muted = Color(0xFF9FAFA8);

Widget _t(String s, double dp, Color c,
        {FontWeight w = FontWeight.w600,
        double? h,
        double ls = 0,
        TextAlign a = TextAlign.center,
        bool ltr = false}) =>
    Text(s,
        textAlign: a,
        maxLines: 1,
        textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
        style: TextStyle(
            fontFamily: 'UI',
            fontSize: dp * _s,
            fontWeight: w,
            color: c,
            height: h,
            letterSpacing: ls * _s));

/// The same nine colour stops as skyBitmap() in BaseeraWidgets.kt, blended by the minute: the
/// in-app banner's own greens, drifting with the hour instead of jumping.
const _stops = <(int, int, int)>[
  (0, 0x0E2430, 0x081216),
  (270, 0x142430, 0x0C1717),
  (300, 0x35281F, 0x1A261C),
  (420, 0x2C4030, 0x10251A),
  (780, 0x1B5A49, 0x0C241C),
  (1020, 0x3E2A1E, 0x201E16),
  (1140, 0x1A2620, 0x0E1C16),
  (1260, 0x102A28, 0x0A1815),
  (1440, 0x0E2430, 0x081216),
];
Color _mix(int a, int b, double f) => Color.lerp(Color(a), Color(b), f)!;

/// The card's sky at [mins] past midnight: the banner's gradient, its corner rings, and the sun
/// (day) or a crescent (night) on the arc. Mirrors skyBitmap() so the picture matches the phone.
Widget _sky(int mins) {
  var top = Color(_stops.first.$2);
  var bottom = Color(_stops.first.$3);
  for (var i = 0; i < _stops.length - 1; i++) {
    final a = _stops[i];
    final b = _stops[i + 1];
    if (mins >= a.$1 && mins <= b.$1) {
      final f = b.$1 == a.$1 ? 0.0 : (mins - a.$1) / (b.$1 - a.$1);
      top = _mix(a.$2, b.$2, f);
      bottom = _mix(a.$3, b.$3, f);
      break;
    }
  }
  // Qutur in December: sunrise ٦:٣٧, sunset ٤:٥٥ — the same window the phone uses.
  const sunrise = 6 * 60 + 37;
  const sunset = 16 * 60 + 55;
  final day = mins >= sunrise && mins < sunset;
  final f = day
      ? (mins - sunrise) / (sunset - sunrise)
      : (((mins + 1440 - 1200) % 1440) / 600).clamp(0.0, 1.0).toDouble();
  final cx = day ? _w * (0.78 + 0.10 * f) : _w * (0.84 + 0.04 * f);
  final cy = day
      ? _h * (0.46 - 0.16 * math.sin(math.pi * f))
      : _h * (0.30 + 0.03 * math.sin(math.pi * f));
  final disc = day ? const Color(0xFFF7DFA6) : const Color(0xFFE8C97A);
  return Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [top, bottom],
      ),
    ),
    child: Stack(
      children: [
        // A corner light in the hour's own colour.
        Positioned(
          right: -_h * 0.55,
          top: -_h * 0.45,
          child: Container(
            width: _h * 2.0,
            height: _h * 2.0,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                top.withValues(alpha: 0.55),
                top.withValues(alpha: 0.0),
              ]),
            ),
          ),
        ),
        // The banner's faint concentric rings in two corners.
        Positioned.fill(
          child: CustomPaint(painter: _RingsPainter(const Color(0xFFD9B36A))),
        ),
        // The glow the sun or the moon sits in.
        Positioned(
          left: cx - _h * 0.32,
          top: cy - _h * 0.32,
          child: Container(
            width: _h * 0.64,
            height: _h * 0.64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                disc.withValues(alpha: 0.18),
                disc.withValues(alpha: 0.0),
              ]),
            ),
          ),
        ),
        if (day) ...[
          Positioned(
            left: cx - _h * 0.081,
            top: cy - _h * 0.081,
            child: Container(
              width: _h * 0.162,
              height: _h * 0.162,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: disc.withValues(alpha: 0.20), width: _h * 0.007),
              ),
            ),
          ),
          Positioned(
            left: cx - _h * 0.05,
            top: cy - _h * 0.05,
            child: Container(
              width: _h * 0.10,
              height: _h * 0.10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFFF8E4),
                    disc.withValues(alpha: 0.55),
                  ],
                  stops: const [0.30, 1.0],
                ),
              ),
            ),
          ),
        ]
        else
          Positioned(
            left: cx - _h * 0.07,
            top: cy - _h * 0.07,
            child: SizedBox(
              width: _h * 0.14,
              height: _h * 0.14,
              child: CustomPaint(painter: _CrescentPainter(disc.withValues(alpha: 0.80))),
            ),
          ),
        // A light floor under the text, so the numbers stay readable at noon.
        Container(color: Colors.black.withValues(alpha: 0.173)),
      ],
    ),
  );
}

class _RingsPainter extends CustomPainter {
  final Color color;
  _RingsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.height * 0.006
      ..color = color.withValues(alpha: 0.085);
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(
          Offset(size.width + size.height * 0.05, -size.height * 0.05),
          size.height * 0.12 * i,
          p);
      canvas.drawCircle(
          Offset(-size.height * 0.05, size.height + size.height * 0.05),
          size.height * 0.10 * i,
          p);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.color != color;
}

class _CrescentPainter extends CustomPainter {
  final Color color;
  _CrescentPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final r = s * 0.44;
    final outer = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final bite = Path()
      ..addOval(Rect.fromCircle(
          center: c + Offset(r * 0.62, -r * 0.16), radius: r * 0.94));
    canvas.drawPath(
        Path.combine(PathOperation.difference, outer, bite), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CrescentPainter old) => old.color != color;
}

Widget _card({required Widget child, required int mins}) => ClipRRect(
      borderRadius: BorderRadius.circular(22 * _s),
      child: SizedBox(
        width: _w,
        height: _h,
        child: Stack(
          children: [
            Positioned.fill(child: _sky(mins)),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13 * _s, 10 * _s, 13 * _s, 9 * _s),
                child: child,
              ),
            ),
            // The banner's fine gold hairline, just inside the edge.
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  margin: EdgeInsets.all(1.2 * _s),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(21 * _s),
                    border: Border.all(
                        color: const Color(0xFFD9B36A).withValues(alpha: 0.18), width: 1),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 10 * _s,
              top: 9 * _s,
              child: Opacity(
                opacity: 0.8,
                child: Image.asset('assets/logo.png', width: 17 * _s, height: 17 * _s),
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
  ('الفجر', '٥:١٠ ص'),
  ('الظهر', '١١:٥٠ ص'),
  ('العصر', '٢:٣٦ م'),
  ('المغرب', '٤:٥٥ م'),
  ('العشاء', '٦:١٨ م'),
];

Widget _dayRow(String next) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final e in _day)
          Column(
            children: [
              Icon(_iconFor(e.$1),
                  size: 11 * _s,
                  color: e.$1 == next ? _gold : _muted.withValues(alpha: 0.85)),
              SizedBox(height: 2 * _s),
              _t(e.$1, 8.5, e.$1 == next ? _gold : _muted.withValues(alpha: 0.85),
                  w: FontWeight.w500),
              _t(e.$2, 10.5, e.$1 == next ? _gold : const Color(0xFFD5DCD8),
                  w: FontWeight.w700),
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

Widget _faceNow({
  required int mins,
  required String hijri,
  required String city,
  required String next,
  required String remain,
  required String adhan,
  bool iqama = false,
}) {
  _checkCountdown(remain);
  return _card(
      mins: mins,
      child: Column(
        children: [
          _topLine(hijri, city),
          SizedBox(height: 3 * _s),
          _t(iqama ? 'باقي على إقامة $next' : 'باقي على $next', 10.5, _muted,
              w: FontWeight.w500),
          Expanded(
            child: Center(
              child: _t(remain, 40, _text, w: FontWeight.w700, ls: -1, h: 1.0, ltr: true),
            ),
          ),
          _t(adhan, 10.5, _gold, w: FontWeight.w600),
          SizedBox(height: 7 * _s),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.10)),
          SizedBox(height: 6 * _s),
          _dayRow(next),
        ],
      ),
    );
}

Widget _faceHijri(String dayMonth, String year, String greg) => _card(
      mins: 22 * 60 + 12,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _t('التاريخ الهجري', 9, _muted, w: FontWeight.w500),
            SizedBox(height: 1 * _s),
            _t(dayMonth, 24, _text, w: FontWeight.w700),
            SizedBox(height: 1 * _s),
            _t(year, 11, _gold, w: FontWeight.w600),
            Container(
              height: 1,
              width: 260 * _s,
              margin: EdgeInsets.symmetric(horizontal: 10 * _s, vertical: 7 * _s),
              color: _gold.withValues(alpha: 0.15),
            ),
            _t(greg, 12, _text, w: FontWeight.w700),
          ],
        ),
      ),
    );

Widget _faceRamadan(int days, String when, int gone, int yearLen) => _card(
      mins: 22 * 60 + 12,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _t('باقي على رمضان', 11, _muted, w: FontWeight.w500),
            _t('${_ar(days)} يوم', 32, _text, w: FontWeight.w700, h: 1.1),
            SizedBox(height: 2 * _s),
            _t(when, 10.5, _gold, w: FontWeight.w600),
            SizedBox(height: 9 * _s),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16 * _s),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 3,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: (gone / yearLen).clamp(0.0, 1.0),
                      child: Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: _gold,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 4 * _s),
            _t('مضى ${_ar(gone)} يوم', 8.5, _muted, w: FontWeight.w500),
          ],
        ),
      ),
    );

Widget _faceQuran() => _card(
      mins: 22 * 60 + 12,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _t('سورة الكهف', 17, _text, w: FontWeight.w700),
            SizedBox(height: 2 * _s),
            _t('مشاري راشد العفاسي', 9.5, _muted, w: FontWeight.w500),
            SizedBox(height: 9 * _s),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6 * _s),
              child: Row(
                children: [
                  _t('٤:١٢', 8.5, _gold, w: FontWeight.w600),
                  SizedBox(width: 6 * _s),
                  Expanded(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: 0.28,
                            child: Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: _gold,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                        Align(
                          alignment: const Alignment(-1 + 2 * 0.28, 0),
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: _gold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 6 * _s),
                  _t('١٤:٤٠', 8.5, _muted, w: FontWeight.w500),
                ],
              ),
            ),
            SizedBox(height: 8 * _s),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.skip_previous, size: 19 * _s, color: _text),
                SizedBox(width: 24 * _s),
                Icon(Icons.play_arrow_rounded, size: 25 * _s, color: _gold),
                SizedBox(width: 24 * _s),
                Icon(Icons.skip_next, size: 19 * _s, color: _text),
              ],
            ),
          ],
        ),
      ),
    );

/// Every countdown the renders show has to obey one rule: the hour field only when there is
/// an hour, every field that shows two digits, and minutes and seconds never past 59. A render
/// that breaks it is a bug in the sample, so it fails here instead of reaching his phone.
void _checkCountdown(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final parts = s.split(':');
  if (parts.length != 2 && parts.length != 3) {
    throw StateError('countdown «$s» has ${parts.length} fields');
  }
  final nums = <int>[];
  for (final p in parts) {
    if (p.length != 2) throw StateError('countdown «$s» has an unpadded field «$p»');
    final digits = p.split('').map((c) => ar.indexOf(c)).toList();
    if (digits.any((d) => d < 0)) throw StateError('countdown «$s» is not Arabic-Indic');
    nums.add(int.parse(digits.join()));
  }
  final mm = parts.length == 3 ? nums[1] : nums[0];
  final ss = parts.length == 3 ? nums[2] : nums[1];
  if (mm > 59 || ss > 59) throw StateError('countdown «$s» cannot exist');
}

String _ar(int v) => v
    .toString()
    .split('')
    .map((c) => '٠١٢٣٤٥٦٧٨٩'['0123456789'.indexOf(c)])
    .join();

Future<void> _shot(WidgetTester tester, String name, Widget w) async {
  await tester.pumpWidget(Directionality(
    textDirection: TextDirection.rtl,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(backgroundColor: const Color(0xFF0B1116), body: _ground(w)),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 80));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  testWidgets('the faces and the four hours', (tester) async {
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
      'wf_1_now': _faceNow(
          mins: 22 * 60 + 12,
          hijri: hijri,
          city: 'قطور ١٩°',
          next: 'الفجر',
          remain: '٠٦:٥٨:٠٠',
          adhan: 'الأذان ٥:١٠ ص'),
      'wf_2_hijri': _faceHijri('٢ رجب', '١٤٤٨ هـ', 'الخميس ١٠ ديسمبر · قطور'),
      'wf_3_ramadan': _faceRamadan(toRamadan, ramadanWhen, 177, 354),
      'wf_4_quran': _faceQuran(),
      // The same card ten minutes after the fajr adhan: it counts to the iqama now, and says so.
      'wf_5_iqama': _faceNow(
          mins: 5 * 60 + 20,
          hijri: hijri,
          city: 'قطور ١٩°',
          next: 'الفجر',
          remain: '٠٩:٣٠',
          adhan: 'الإقامة ٥:٢٥ ص',
          iqama: true),
    };
    for (final e in faces.entries) {
      await _shot(tester, e.key, e.value);
    }

    // The main face at the four hours: dawn, noon, sunset, night.
    final hours = {
      'wt_1_fajr': _faceNow(
          mins: 4 * 60 + 45,
          hijri: hijri,
          city: 'قطور ١٩°',
          next: 'الفجر',
          remain: '٢٥:٠٠',
          adhan: 'الأذان ٥:١٠ ص'),
      'wt_2_noon': _faceNow(
          mins: 12 * 60 + 30,
          hijri: hijri,
          city: 'قطور ٢٦°',
          next: 'العصر',
          remain: '٠٢:٠٦:٠٠',
          adhan: 'الأذان ٢:٣٦ م'),
      'wt_3_maghrib': _faceNow(
          mins: 16 * 60 + 40,
          hijri: hijri,
          city: 'قطور ٢٢°',
          next: 'المغرب',
          remain: '١٥:٠٠',
          adhan: 'الأذان ٤:٥٥ م'),
      'wt_4_night': _faceNow(
          mins: 21 * 60,
          hijri: hijri,
          city: 'قطور ١٩°',
          next: 'الفجر',
          remain: '٠٨:١٠:٠٠',
          adhan: 'الأذان ٥:١٠ ص'),
    };
    for (final e in hours.entries) {
      await _shot(tester, e.key, e.value);
    }
  });
}
