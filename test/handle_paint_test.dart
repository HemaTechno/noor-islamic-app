import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/card_share.dart';

void main() {
  test('the handle band renders at the bottom of the image', () async {
    // الخط الافتراضي في الاختبارات (Ahem) بيرسم كل حرف مربع، فبنحمّل خط حقيقي
    // باسم Roboto عشان نشوف النص نفسه مش مربعات.
    final loader = FontLoader('Roboto');
    for (final path in ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf']) {
      final f = File(path);
      if (f.existsSync()) {
        loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
      }
    }
    await loader.load();
    const w = 720.0;
    const h = 400.0;
    const band = 44.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final out = Size(w, h + band);
    canvas.drawRect(Offset.zero & out, Paint()..color = const Color(0xFF12211B));
    canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF1B2B24));
    paintHandle(canvas, out, band);
    final img = await recorder.endRecording().toImage(out.width.round(), out.height.round());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('/tmp/handle_band.png');
    await f.writeAsBytes(data!.buffer.asUint8List());
    expect(await f.length(), greaterThan(2000));
  });
}
