import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../icons.dart';
import '../theme.dart';

/// أربع اتجاهات مختلفة لكليب التصدير، كلها ١٠٨٠×١٠٨٠. النص هو البطل في الأربعة:
/// الآية في النص، واسم السورة والقارئ فوق، وشريط التقدم والوقت تحت.
enum FrameStyle { photo, pattern, calligraphy, mushaf, plain }

class ExportFrame extends StatelessWidget {
  final AppTheme t;
  final FrameStyle style;
  final String surahName;
  final String reciterName;
  final List<String> words;
  final double progress;
  final String elapsed;
  final String? avatarAsset;

  const ExportFrame({
    super.key,
    required this.t,
    required this.style,
    required this.surahName,
    required this.reciterName,
    required this.words,
    required this.progress,
    required this.elapsed,
    this.avatarAsset,
  });

  static const _d = '٠١٢٣٤٥٦٧٨٩';
  static String _ar(String v) {
    final b = StringBuffer();
    for (final ch in v.split('')) {
      final i = '0123456789'.indexOf(ch);
      b.write(i >= 0 ? _d[i] : ch);
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    // المقياس على البُعد الأصغر، عشان في ١٩٢٠×١٠٨٠ الكلام ما يطلعش ضخم.
    final k = size.shortestSide / 1080.0;
    double s(double v) => v * k;
    switch (style) {
      case FrameStyle.photo:
        return _photo(s);
      case FrameStyle.pattern:
        return _pattern(s);
      case FrameStyle.calligraphy:
        return _calligraphy(s);
      case FrameStyle.mushaf:
        return _mushaf(s);
      case FrameStyle.plain:
        return _plain(s);
    }
  }

  // ── ١) صورة مسجد وقت الغروب، والنص على تدرّج قوي ──────────────────────────
  Widget _photo(double Function(double) s) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset('assets/banner_mosque.jpg', fit: BoxFit.cover),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                t.bgTop.withValues(alpha: 0.55),
                t.bgTop.withValues(alpha: 0.78),
                t.bgBottom.withValues(alpha: 0.96),
              ],
              stops: const [0, 0.45, 1],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(s(110), s(56), s(110), s(50)),
          child: Column(
            children: [
              _head(s, ink: t.text, gold: t.gold),
              Expanded(child: Center(child: _ayah(s, color: t.gold, size: 70))),
              _foot(s, ink: t.text),
            ],
          ),
        ),
      ],
    );
  }

  // ── ٢) نقش هندسي ذهبي على أسود، من غير أي صورة ────────────────────────────
  Widget _pattern(double Function(double) s) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.2),
              radius: 1.1,
              colors: [const Color(0xFF12211C), const Color(0xFF080D0B)],
            ),
          ),
        ),
        CustomPaint(painter: _PatternPainter(gold: t.gold.withValues(alpha: 0.16))),
        Padding(
          padding: EdgeInsets.fromLTRB(s(120), s(58), s(120), s(52)),
          child: Column(
            children: [
              _head(s, ink: t.text, gold: t.gold),
              Expanded(
                child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: s(34), vertical: s(30)),
                    decoration: BoxDecoration(
                      border: Border.symmetric(
                        horizontal: BorderSide(color: t.gold.withValues(alpha: 0.55), width: s(2)),
                      ),
                    ),
                    child: _ayah(s, color: t.text, size: 70),
                  ),
                ),
              ),
              _foot(s, ink: t.text),
            ],
          ),
        ),
      ],
    );
  }

  // ── ٣) تدرّج هادي وخيال الخط، النص كبير ونضيف ─────────────────────────────
  Widget _calligraphy(double Function(double) s) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [const Color(0xFF0F231C), const Color(0xFF07110E)],
            ),
          ),
        ),
        Positioned(
          left: s(30),
          right: s(30),
          bottom: -s(40),
          child: Opacity(
            opacity: 0.055,
            child: Image.asset('assets/calligraphy_allah.png', fit: BoxFit.contain),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(s(110), s(56), s(110), s(50)),
          child: Column(
            children: [
              _head(s, ink: t.text, gold: t.gold),
              Expanded(
                child: Center(
                  child: _ayah(s, color: t.text, size: 74, glow: t.gold.withValues(alpha: 0.18)),
                ),
              ),
              _foot(s, ink: t.text),
            ],
          ),
        ),
      ],
    );
  }

  // ── ٥) بسيط: من غير أي زخرفة، تدرّج هادي وكلام واضح ────────────────────────
  Widget _plain(double Function(double) s) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [t.bgTop, t.bgBottom],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(s(110), s(56), s(110), s(50)),
          child: Column(
            children: [
              _head(s, ink: t.text, gold: t.gold),
              Expanded(child: Center(child: _ayah(s, color: t.text, size: 70))),
              _foot(s, ink: t.text),
            ],
          ),
        ),
      ],
    );
  }

  // ── ٤) صفحة مصحف: ورق فاتح، إطار ذهبي، وحبر غامق ──────────────────────────
  Widget _mushaf(double Function(double) s) {
    const paper = Color(0xFFF4ECD8);
    const ink = Color(0xFF23201A);
    return Container(
      color: paper,
      padding: EdgeInsets.all(s(34)),
      child: Container(
        padding: EdgeInsets.fromLTRB(s(42), s(40), s(42), s(36)),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFB08A3E), width: s(3)),
          borderRadius: BorderRadius.circular(s(8)),
        ),
        child: Container(
          padding: EdgeInsets.fromLTRB(s(26), s(26), s(26), s(24)),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFB08A3E).withValues(alpha: 0.45), width: s(1.4)),
            borderRadius: BorderRadius.circular(s(6)),
          ),
          child: Column(
            children: [
              _head(s, ink: ink, gold: const Color(0xFF8A6A24)),
              Expanded(child: Center(child: _ayah(s, color: ink, size: 70))),
              _foot(s, ink: ink, gold: const Color(0xFF8A6A24), light: true),
            ],
          ),
        ),
      ),
    );
  }

  Widget _head(double Function(double) s, {required Color ink, required Color gold}) {
    return Row(
      children: [
        ClipOval(
          child: avatarAsset == null
              ? Container(
                  width: s(76),
                  height: s(76),
                  color: gold.withValues(alpha: 0.15),
                  child: Center(child: AppIcon('book', size: s(30), color: gold)),
                )
              : Image.asset(avatarAsset!,
                  width: s(76), height: s(76), fit: BoxFit.cover),
        ),
        SizedBox(width: s(16)),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(surahName,
                style: TextStyle(
                    fontFamily: 'Amiri',
                    fontWeight: FontWeight.w700,
                    color: gold,
                    fontSize: s(44),
                    height: 1.35)),
            Text(reciterName,
                style: TextStyle(fontFamily: 'UI', color: ink.withValues(alpha: 0.62), fontSize: s(22))),
          ],
        ),
        const Spacer(),
        Container(
          width: s(62),
          height: s(62),
          decoration: BoxDecoration(shape: BoxShape.circle, color: gold),
          child: Center(child: AppIcon('pause', size: s(24), color: const Color(0xFF0B1410))),
        ),
      ],
    );
  }

  Widget _ayah(double Function(double) s,
      {required Color color, required double size, Color? glow}) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Text(
        words.join(' '),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'AmiriQuran',
          color: color,
          fontSize: s(size),
          height: 1.85,
          shadows: glow == null ? null : [Shadow(color: glow, blurRadius: s(40))],
        ),
      ),
    );
  }

  Widget _foot(double Function(double) s,
      {required Color ink, Color? gold, bool light = false}) {
    final g = gold ?? (light ? const Color(0xFF8A6A24) : t.gold);
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(s(5)),
          child: Stack(
            children: [
              Container(height: s(8), color: ink.withValues(alpha: 0.16)),
              FractionallySizedBox(
                widthFactor: progress.clamp(0.0, 1.0),
                child: Container(height: s(8), color: g),
              ),
            ],
          ),
        ),
        SizedBox(height: s(18)),
        Row(
          children: [
            Image.asset('assets/logo_mark.png', width: s(34), filterQuality: FilterQuality.high),
            SizedBox(width: s(8)),
            Text('بصيرة',
                style: TextStyle(
                    fontFamily: 'UI', color: ink.withValues(alpha: 0.55), fontSize: s(22))),
            const Spacer(),
            Text(_ar(elapsed),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    fontFamily: 'UI',
                    color: ink.withValues(alpha: 0.72),
                    fontSize: s(24),
                    fontFeatures: const [ui.FontFeature.tabularFigures()])),
          ],
        ),
      ],
    );
  }
}

/// نقش نجمة ثمانية متكرر: خطوط ذهبية رفيعة على أسود، مش بيزاحم النص.
class _PatternPainter extends CustomPainter {
  final Color gold;
  _PatternPainter({required this.gold});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    const step = 135.0;
    for (var y = -step; y < size.height + step; y += step) {
      for (var x = -step; x < size.width + step; x += step) {
        final c = Offset(x, y);
        final r = step * 0.42;
        canvas.drawCircle(c, r * 0.62, p);
        final path = Path();
        for (var i = 0; i < 8; i++) {
          final a = math.pi / 4 * i;
          final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        canvas.drawPath(path, p);
        canvas.drawCircle(c, r * 1.24, p);
      }
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.gold != gold;
}
