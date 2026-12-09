import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/export/export_timeline.dart';
import 'package:baseera/quran_full.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const style = TextStyle(fontFamily: 'AmiriQuran', fontSize: 84, height: 1.9);
  const maxWidth = 888.0; // ١٠٨٠ ناقص ٩٦ من كل ناحية

  test('كل كلمة بتظهر، والكلمة اللي بتتقرأ دايمًا جوه الكادر', () async {
    await _fonts();
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
    final s = Quran.surahs[66]; // الملك
    final ayahs = [for (var i = 0; i < 5; i++) s.ayahs[i].replaceAll('\ufeff', '').trim()];
    const seconds = [9.0, 12.0, 21.0, 7.0, 8.5];

    final frames = ExportTimeline.frames(
      ayahs: ayahs,
      seconds: seconds,
      firstAyah: 1,
      ayahCount: 30,
      fps: 30,
      maxWidth: maxWidth,
      style: style,
    ).toList();

    expect(frames.length, (seconds.fold<double>(0, (a, b) => a + b) * 30).round());
    expect(frames.first.ayahNumber, 1);
    expect(frames.last.ayahNumber, 5);
    expect(frames.first.progress, lessThan(0.01));
    expect(frames.last.progress, greaterThan(0.99));

    // مفيش إطار بيتعدى السطور المسموح، ومفيش كلمة ضايعة
    final seen = <String>{};
    for (final f in frames) {
      final p = TextPainter(
        text: TextSpan(text: f.words.join(' '), style: style),
        textDirection: TextDirection.rtl,
        maxLines: 4,
      )..layout(maxWidth: maxWidth);
      expect(p.didExceedMaxLines, isFalse, reason: f.words.join(' '));
      expect(f.active, inInclusiveRange(0, f.words.length - 1));
      seen.addAll(f.words);
    }
    for (final a in ayahs) {
      for (final w in a.split(RegExp(r'\s+'))) {
        expect(seen.contains(w), isTrue, reason: 'الكلمة مش ظاهرة في أي إطار: $w');
      }
    }
  });
}
