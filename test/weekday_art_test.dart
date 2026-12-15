import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _days = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];
const _faces = {
  'ruqaa': 'assets/fonts/ArefRuqaa-Bold.ttf',
  'jomhuria': 'assets/fonts/Jomhuria-Regular.ttf',
  'amiri': 'assets/fonts/Amiri-Bold.ttf',
};

void main() {
  test('render weekday candidates', () async {
    for (final f in _faces.entries) {
      final loader = FontLoader('F_${f.key}');
      loader.addFont(Future.value(ByteData.view(File(f.value).readAsBytesSync().buffer)));
      await loader.load();
    }
    for (final f in _faces.keys) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const w = 1000.0;
      final h = 260.0 * _days.length;
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF1B1B22));
      for (var i = 0; i < _days.length; i++) {
        final tp = TextPainter(
          text: TextSpan(
            text: _days[i],
            style: TextStyle(
              fontFamily: 'F_$f',
              fontSize: 150,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          textDirection: TextDirection.rtl,
        )..layout();
        tp.paint(canvas, Offset((w - tp.width) / 2, i * 260 + (260 - tp.height) / 2));
      }
      final img = await recorder.endRecording().toImage(w.toInt(), h.toInt());
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      await File('/downloads/days_$f.png').writeAsBytes(data!.buffer.asUint8List());
    }
  });
}
