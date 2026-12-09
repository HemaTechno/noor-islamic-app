import 'package:flutter/material.dart';

/// جدول الفيديو: إيه اللي بيتعرض في كل لحظة.
///
/// الآية الطويلة مبتتقصّش. الكلمات بتتقسم لمقاطع كل مقطع بيدخل في عدد السطور
/// المسموح، والمقطع بيتغيّر لما الكلمة اللي بتتقرأ تخرج منه. الكلمة اللي بتتقرأ
/// بتفضل ظاهرة دايمًا، والترتيب ما بيتلخبطش.
class FrameSpec {
  /// الكلمات الظاهرة في الإطار.
  final List<String> words;

  /// الكلمة اللي بتتقرأ، بترقيم داخل [words].
  final int active;

  /// رقم الآية داخل السورة، وعدد آيات السورة.
  final int ayahNumber;
  final int ayahCount;

  /// من ٠ لـ١ على مدى الفيديو كله.
  final double progress;

  /// الوقت المتبقي بالثواني.
  final double remaining;

  const FrameSpec({
    required this.words,
    required this.active,
    required this.ayahNumber,
    required this.ayahCount,
    required this.progress,
    required this.remaining,
  });

  String get remainingLabel {
    final s = remaining.round().clamp(0, 359999);
    final mm = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return '-$mm:$ss';
  }
}

/// مقطع ظاهر: من كلمة [start] لكلمة [end] (الاتنين شاملين).
typedef _Chunk = ({int start, int end});

class ExportTimeline {
  /// [ayahs] نصوص الآيات المختارة بالترتيب، و[seconds] مدة كل واحدة زي ما التلاوة بتقولها.
  /// [maxWidth] و[style] لازم يكونوا نفس مقاس الكادر عشان القياس يطابق اللي بيتعرض.
  static Iterable<FrameSpec> frames({
    required List<String> ayahs,
    required List<double> seconds,
    required int firstAyah,
    required int ayahCount,
    required double fps,
    required double maxWidth,
    required TextStyle style,
    int maxLines = 4,
  }) sync* {
    assert(ayahs.length == seconds.length);
    final total = seconds.fold<double>(0, (a, b) => a + b);
    var done = 0.0;
    for (var a = 0; a < ayahs.length; a++) {
      final words = ayahs[a].split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      if (words.isEmpty) continue;
      final chunks = _chunks(words, maxWidth, style, maxLines);
      final dur = seconds[a];
      final n = (dur * fps).round().clamp(1, 1 << 30);
      for (var f = 0; f < n; f++) {
        final t = dur * (f / n); // ثانية داخل الآية
        final w = _wordAt(words, t, dur);
        final c = chunks.firstWhere((c) => w <= c.end, orElse: () => chunks.last);
        yield FrameSpec(
          words: words.sublist(c.start, c.end + 1),
          active: (w - c.start).clamp(0, c.end - c.start),
          ayahNumber: firstAyah + a,
          ayahCount: ayahCount,
          progress: total <= 0 ? 0 : ((done + t) / total).clamp(0.0, 1.0),
          remaining: total - done - t,
        );
      }
      done += dur;
    }
  }

  /// مدة الكلمة بتتناسب مع طولها: الكلمة الطويلة بتاخد وقت أطول.
  static int _wordAt(List<String> words, double t, double dur) {
    var all = 0.0;
    for (final w in words) {
      all += w.length + 1;
    }
    var acc = 0.0;
    for (var i = 0; i < words.length; i++) {
      acc += words[i].length + 1;
      if (t < dur * acc / all) return i;
    }
    return words.length - 1;
  }

  /// تقسيم كلمات الآية لمقاطع، كل مقطع بيدخل في [maxLines] سطر بالعرض المعطى.
  /// كلمة واحدة طويلة أوي بتاخد مقطع لوحدها ومش بتتقص.
  static List<_Chunk> _chunks(List<String> words, double maxWidth, TextStyle style, int maxLines) {
    final out = <_Chunk>[];
    var start = 0;
    while (start < words.length) {
      var end = start;
      while (end + 1 < words.length &&
          _fits(words.sublist(start, end + 2), maxWidth, style, maxLines)) {
        end++;
      }
      out.add((start: start, end: end));
      start = end + 1;
    }
    return out;
  }

  static bool _fits(List<String> words, double maxWidth, TextStyle style, int maxLines) {
    final p = TextPainter(
      text: TextSpan(text: words.join(' '), style: style),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      maxLines: maxLines,
    )..layout(maxWidth: maxWidth);
    return !p.didExceedMaxLines;
  }
}
