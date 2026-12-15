import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// معاينة تصميم: كارت الودجت الجديد 600×332 (نفس نسبة 960×532)، بخطوطنا.
Future<void> _load(String family, List<String> paths) async {
  final l = FontLoader(family);
  for (final p in paths) {
    final f = File(p);
    if (f.existsSync()) l.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  test('roofa-style preview', () async {
    await _load('Day', ['assets/fonts/ArefRuqaa-Bold.ttf']);
    await _load('Digits', ['assets/fonts/DigitsBold.ttf']);
    await _load('UI', ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf']);

    const w = 600.0, h = 332.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);

    c.drawRect(const Rect.fromLTWH(0, 0, w, h),
        Paint()..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(w, h),
            [const Color(0xFF14181C), const Color(0xFF232B31)]));

    final card = RRect.fromRectAndRadius(const Rect.fromLTWH(9, 7, w - 18, h - 14), const Radius.circular(26));
    c.drawRRect(card, Paint()..shader = ui.Gradient.linear(const Offset(0, 7), const Offset(0, h - 7),
        [const Color(0x30FFFFFF), const Color(0x16FFFFFF)]));
    c.drawRRect(card, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = const Color(0x55FFFFFF));

    // السطر العلوي: هجري · ميلادي، رفيع وهادي عند الحد
    final top = TextPainter(
      text: const TextSpan(
          text: '١٥ رجب ١٤٤٨ · ٤ يوليو ٢٠٢٧',
          style: TextStyle(fontFamily: 'UI', fontSize: 11, color: Color(0xB3FFFFFF), fontWeight: FontWeight.w500)),
      textDirection: TextDirection.rtl,
    )..layout();
    top.paint(c, Offset((w - top.width) / 2, 12));

    // الساعة: كبيرة جدًا، رمادي باهت، وتتلاشى لتحت
    final clock = TextPainter(
      text: const TextSpan(text: '05:41', style: TextStyle(fontFamily: 'Digits', fontSize: 100, color: Color(0xFFB4BABC))),
      textDirection: TextDirection.ltr,
    )..layout();
    final clockCapH = 74.0; // ارتفاع أرقام DigitsBold عند 100px
    const targetCapH = 128.0, targetClockW = 336.0;
    final csY = targetCapH / clockCapH;
    final csX = targetClockW / clock.width;
    final padTop = (clock.height - clockCapH) / 2 * csY;
    final clockTop = 60.0 - padTop;
    final cw = clock.width * csX, ch = clock.height * csY;
    c.saveLayer(Rect.fromLTWH(0, clockTop, w, ch), Paint());
    c.save();
    c.translate((w - cw) / 2, clockTop);
    c.scale(csX, csY);
    clock.paint(c, Offset.zero);
    c.restore();
    final fade = Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = ui.Gradient.linear(
        Offset(0, clockTop + ch * 0.30),
        Offset(0, clockTop + ch * 0.98),
        [const Color(0xFFFFFFFF), const Color(0x00FFFFFF)],
        [0.0, 1.0],
      );
    c.drawRect(Rect.fromLTWH(0, clockTop + ch * 0.30, w, ch), fade);
    c.restore();

    // اسم اليوم: بطل الكارت، بيتقاطع مع النص التحتاني للساعة
    final day = TextPainter(
      text: const TextSpan(text: 'الأربعاء', style: TextStyle(fontFamily: 'Day', fontSize: 100, color: Color(0xFFFFFFFF))),
      textDirection: TextDirection.rtl,
    )..layout();
    const targetDayW = 500.0, targetDayH = 172.0;
    final dsX = targetDayW / day.width, dsY = targetDayH / day.height;
    final dw = day.width * dsX, dh = day.height * dsY;
    c.save();
    c.translate((w - dw) / 2, 96);
    c.scale(dsX, dsY);
    day.paint(c, Offset.zero);
    c.restore();

    // صف المواقيت ملزوق تحت
    const names = ['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
    const times = ['05:12', '06:33', '11:52', '14:55', '17:11', '18:29'];
    const nextIdx = 3;
    final colW = (w - 40) / 6;
    for (var i = 0; i < 6; i++) {
      final x = w - 20 - colW * (i + 0.5);
      final n = TextPainter(
        text: TextSpan(text: names[i], style: const TextStyle(fontFamily: 'UI', fontSize: 12, color: Color(0xE6FFFFFF), fontWeight: FontWeight.w500)),
        textDirection: TextDirection.rtl,
      )..layout();
      n.paint(c, Offset(x - n.width / 2, 268));
      if (i == nextIdx) {
        c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 304), width: colW * 0.94, height: 33), const Radius.circular(17)),
          Paint()..color = const Color(0xFFF2564B),
        );
      }
      final t = TextPainter(
        text: TextSpan(text: times[i], style: TextStyle(fontFamily: 'UI', fontSize: 15.5, color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(c, Offset(x - t.width / 2, 295));
    }

    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    await File('/downloads/baseera_roofa_preview.png').writeAsBytes(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('clock cw=$cw ch=$ch csX=$csX csY=$csY top=$clockTop | day dw=$dw dh=$dh dsX=$dsX dsY=$dsY');
  });
}
