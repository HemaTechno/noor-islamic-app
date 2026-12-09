import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../mushaf_lines.dart';
import '../quran_full.dart';
import '../theme.dart';
import '../util.dart';

/// Four clearly different directions for the mushaf page, so the choice is a design choice
/// and not a colour one. Every direction is drawn from the theme's paper and ink, and only
/// the accents change with the design.
enum MushafDesign { madani, quiet, band, ornate }

class MushafDesignPage extends StatelessWidget {
  final AppTheme t;
  final int page;
  final MushafDesign design;
  final double size;

  const MushafDesignPage({
    super.key,
    required this.t,
    required this.page,
    required this.design,
    this.size = 19,
  });

  // ── palettes ────────────────────────────────────────────────────────────────
  Color get paper => switch (design) {
        MushafDesign.madani => const Color(0xFFFBF6EA),
        MushafDesign.quiet => const Color(0xFFFDFBF6),
        MushafDesign.band => const Color(0xFFFBF7EC),
        MushafDesign.ornate => const Color(0xFFF6EEDC),
      };

  Color get ink => switch (design) {
        MushafDesign.madani => const Color(0xFF241F17),
        MushafDesign.quiet => const Color(0xFF1D1A15),
        MushafDesign.band => const Color(0xFF16302C),
        MushafDesign.ornate => const Color(0xFF2A2118),
      };

  /// The design's own accent: gold for the classic page, grey for the quiet one, teal for the
  /// banded page, and deep burgundy under gold for the ornamented one.
  Color get accent => switch (design) {
        MushafDesign.madani => const Color(0xFFB08A3E),
        MushafDesign.quiet => const Color(0xFF9A9287),
        MushafDesign.band => const Color(0xFF0F4C48),
        MushafDesign.ornate => const Color(0xFF8A6A24),
      };

  Color get accent2 => switch (design) {
        MushafDesign.madani => const Color(0xFFB08A3E),
        MushafDesign.quiet => const Color(0xFFB8B0A4),
        MushafDesign.band => const Color(0xFFB4703A),
        MushafDesign.ornate => const Color(0xFF6B2B2B),
      };

  /// How tightly the page is set: the ornamented page is the densest, the quiet one the airiest.
  double get leading => switch (design) {
        MushafDesign.madani => 1.72,
        MushafDesign.quiet => 2.05,
        MushafDesign.band => 1.70,
        MushafDesign.ornate => 1.52,
      };

  double get inset => switch (design) {
        MushafDesign.madani => 31,
        MushafDesign.quiet => 30,
        MushafDesign.band => 30,
        MushafDesign.ornate => 34,
      };

  String _surahName(int n) =>
      n >= 1 && n <= Quran.surahs.length ? Quran.surahs[n - 1].shortName : '';

  double _measure(String s, double fs) {
    final tp = TextPainter(
      text: TextSpan(
          text: s, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: fs, height: 1.2)),
      textDirection: TextDirection.rtl,
      maxLines: 1,
    )..layout();
    final w = tp.width;
    tp.dispose();
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final rows = MushafLines.of(page);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ColoredBox(
        color: design == MushafDesign.band ? accent : paper,
        child: LayoutBuilder(builder: (ctx, box) {
          final w = box.maxWidth - inset * 2;
          final h = box.maxHeight - inset * 2;
          return Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(inset - 9),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: paper),
                  ),
                ),
              ),
              Positioned.fill(child: CustomPaint(painter: _frame())),
              Padding(
                padding: EdgeInsets.fromLTRB(inset, inset, inset, inset),
                child: rows.isEmpty ? const SizedBox.shrink() : _page(rows, w, h),
              ),
            ],
          );
        }),
      ),
    );
  }

  CustomPainter _frame() => switch (design) {
        MushafDesign.madani => _MadaniFrame(accent),
        MushafDesign.quiet => _QuietFrame(accent2),
        MushafDesign.band => _BandFrame(accent, paper),
        MushafDesign.ornate => _OrnateFrame(accent, accent2, paper),
      };

  Widget _page(List<MushafLine> rows, double w, double h) {
    var widest = 0.0;
    for (final l in rows) {
      if (!l.isText) continue;
      final m = _measure(l.plain, size);
      if (m > widest) widest = m;
    }
    final fs = widest > 0 ? (size * w / widest).clamp(size * 0.55, size * 1.6) : size;

    final headH = fs *
        switch (design) {
          MushafDesign.madani => 2.5,
          MushafDesign.quiet => 3.0,
          MushafDesign.band => 3.3,
          MushafDesign.ornate => 3.4,
        };
    final footH = fs * 1.9;
    final bodyH = (h - headH - footH).clamp(0.0, double.infinity);
    final lineH = (bodyH / rows.length).clamp(0.0, fs * leading);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: headH, child: _head(rows, fs)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final l in rows)
                SizedBox(
                  height: lineH,
                  child: Center(
                    widthFactor: 1,
                    child: l.t == 'h'
                        ? _bandSlot(fs)
                        : l.t == 'b'
                            ? Text(basmala,
                                maxLines: 1,
                                style: TextStyle(
                                    fontFamily: 'AmiriQuran',
                                    color: ink,
                                    fontSize: fs * 0.9,
                                    height: 1.2))
                            : _line(l, fs),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: footH, child: _foot(fs)),
      ],
    );
  }

  String _titleOf(List<MushafLine> rows) {
    for (final l in rows) {
      if (l.t == 'h' && l.x.isNotEmpty) return l.x;
    }
    for (final l in rows) {
      final f = l.f.where((e) => e.text != null).toList();
      if (f.isNotEmpty) return 'سورة ${_surahName(f.first.surah)}';
    }
    return '';
  }

  Widget _head(List<MushafLine> rows, double fs) {
    final title = _titleOf(rows);
    final juz = ((page - 1) ~/ 20) + 1;
    switch (design) {
      case MushafDesign.quiet:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title,
                style: TextStyle(
                    fontFamily: 'Amiri',
                    fontWeight: FontWeight.w700,
                    color: ink.withValues(alpha: 0.85),
                    fontSize: fs * 0.86)),
            const SizedBox(height: 2),
            Text('الجزء ${ar('$juz')} · صفحة ${ar('$page')}',
                style: TextStyle(
                    fontFamily: 'UI', color: accent2, fontSize: fs * 0.52)),
          ],
        );
      case MushafDesign.band:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: EdgeInsets.symmetric(vertical: fs * 0.3, horizontal: fs),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(fs * 0.35),
              ),
              child: Text(title,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Amiri',
                      fontWeight: FontWeight.w700,
                      color: paper,
                      fontSize: fs * 0.92)),
            ),
            SizedBox(height: fs * 0.45),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('الجزء ${ar('$juz')}',
                    style: TextStyle(
                        fontFamily: 'UI', color: accent, fontSize: fs * 0.56)),
                Text('صفحة ${ar('$page')}',
                    style: TextStyle(
                        fontFamily: 'UI', color: accent, fontSize: fs * 0.56)),
              ],
            ),
          ],
        );
      case MushafDesign.ornate:
        return Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(child: CustomPaint(painter: _ArchPainter(accent, accent2))),
            Padding(
              padding: EdgeInsets.only(top: fs * 0.75),
              child: Text(title,
                  maxLines: 1,
                  style: TextStyle(
                      fontFamily: 'Amiri',
                      fontWeight: FontWeight.w700,
                      color: accent2,
                      fontSize: fs * 0.9)),
            ),
            Positioned(
              bottom: 0,
              right: fs * 0.2,
              child: Text('الجزء ${ar('$juz')}',
                  style: TextStyle(
                      fontFamily: 'UI', color: accent2, fontSize: fs * 0.5)),
            ),
            Positioned(
              bottom: 0,
              left: fs * 0.2,
              child: Text('صفحة ${ar('$page')}',
                  style: TextStyle(
                      fontFamily: 'UI', color: accent2, fontSize: fs * 0.5)),
            ),
          ],
        );
      case MushafDesign.madani:
        return Row(
          children: [
            Text('الجزء ${ar('$juz')}',
                style: TextStyle(fontFamily: 'UI', fontSize: fs * 0.62, color: accent)),
            Expanded(
              child: Center(
                child: title.isEmpty
                    ? const SizedBox.shrink()
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ornament(fs),
                          Flexible(
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: fs * 0.8, vertical: fs * 0.22),
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color: accent.withValues(alpha: 0.85), width: 1),
                                borderRadius: BorderRadius.circular(fs * 0.4),
                              ),
                              child: Text(title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontFamily: 'Amiri',
                                      fontWeight: FontWeight.w700,
                                      color: accent,
                                      fontSize: fs * 0.92,
                                      height: 1.5)),
                            ),
                          ),
                          _ornament(fs),
                        ],
                      ),
              ),
            ),
            Text('صفحة ${ar('$page')}',
                style: TextStyle(fontFamily: 'UI', fontSize: fs * 0.62, color: accent)),
          ],
        );
    }
  }

  Widget _foot(double fs) {
    switch (design) {
      case MushafDesign.quiet:
        return Center(
          child: Text(ar('$page'),
              style: TextStyle(
                  fontFamily: 'UI',
                  fontSize: fs * 0.6,
                  color: accent2,
                  fontWeight: FontWeight.w500)),
        );
      case MushafDesign.band:
        return Center(
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: fs * 0.7, vertical: fs * 0.12),
            decoration: BoxDecoration(
              color: accent2,
              borderRadius: BorderRadius.circular(fs * 0.3),
            ),
            child: Text(ar('$page'),
                style: TextStyle(
                    fontFamily: 'UI',
                    fontSize: fs * 0.6,
                    fontWeight: FontWeight.w700,
                    color: paper)),
          ),
        );
      case MushafDesign.ornate:
        return Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _flourish(fs),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: fs * 0.35),
                child: Text(ar('$page'),
                    style: TextStyle(
                        fontFamily: 'UI',
                        fontSize: fs * 0.62,
                        fontWeight: FontWeight.w600,
                        color: accent2)),
              ),
              _flourish(fs),
            ],
          ),
        );
      case MushafDesign.madani:
        return Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ornament(fs),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: fs * 0.4),
                child: Text(ar('$page'),
                    style: TextStyle(
                        fontFamily: 'UI',
                        fontSize: fs * 0.72,
                        fontWeight: FontWeight.w600,
                        color: accent)),
              ),
              _ornament(fs),
            ],
          ),
        );
    }
  }

  Widget _bandSlot(double fs) => Center(
        child: design == MushafDesign.quiet
            ? const SizedBox.shrink()
            : _ornament(fs * 1.3),
      );

  Widget _ornament(double fs) => SizedBox(
        width: fs * 1.5,
        height: fs * 0.9,
        child: CustomPaint(painter: _OrnPainter(accent)),
      );

  Widget _flourish(double fs) => SizedBox(
        width: fs * 1.6,
        height: fs * 0.9,
        child: CustomPaint(painter: _FlourishPainter(accent2, accent)),
      );

  Widget _line(MushafLine l, double fs) {
    final spans = <InlineSpan>[];
    for (final f in l.f) {
      if (f.text == null) {
        spans.add(WidgetSpan(
            alignment: PlaceholderAlignment.middle, child: _rosette(f.ayah, fs)));
      } else {
        spans.add(TextSpan(text: '${f.text} '));
      }
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        TextSpan(children: spans),
        maxLines: 1,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
        style: TextStyle(fontFamily: 'AmiriQuran', color: ink, fontSize: fs, height: 1.3),
      ),
    );
  }

  /// The ayah number, drawn the way each direction would draw it.
  Widget _rosette(int n, double fs) {
    final d = fs * (design == MushafDesign.quiet ? 0.62 : 0.78);
    final label = Text(ar('$n'),
        style: TextStyle(
            fontFamily: 'UI',
            fontSize: fs * 0.4,
            height: 1,
            fontWeight: FontWeight.w600,
            color: design == MushafDesign.band ? accent : accent2));
    return Container(
      width: d,
      height: d,
      margin: EdgeInsets.symmetric(horizontal: fs * 0.12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (design) {
          MushafDesign.quiet => Colors.transparent,
          MushafDesign.band => accent.withValues(alpha: 0.10),
          _ => accent.withValues(alpha: 0.10),
        },
        border: switch (design) {
          MushafDesign.quiet => null,
          MushafDesign.band => Border.all(color: accent.withValues(alpha: 0.75), width: 0.9),
          _ => Border.all(color: accent.withValues(alpha: 0.8), width: 0.9),
        },
      ),
      child: design == MushafDesign.ornate
          ? CustomPaint(painter: _StarPainter(accent), child: Center(child: label))
          : label,
    );
  }
}

// ── frames ──────────────────────────────────────────────────────────────────

class _MadaniFrame extends CustomPainter {
  final Color gold;
  _MadaniFrame(this.gold);

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = gold.withValues(alpha: 0.9);
    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = gold.withValues(alpha: 0.55);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(8, 8, size.width - 16, size.height - 16), const Radius.circular(6)),
        outer);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(15, 15, size.width - 30, size.height - 30), const Radius.circular(4)),
        inner);
    final diamond = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = gold.withValues(alpha: 0.85);
    final dot = Paint()..color = gold.withValues(alpha: 0.7);
    for (final c in [
      Offset(11.5, 11.5),
      Offset(size.width - 11.5, 11.5),
      Offset(11.5, size.height - 11.5),
      Offset(size.width - 11.5, size.height - 11.5),
    ]) {
      canvas.drawPath(_diamond(c, 5.5), diamond);
      canvas.drawCircle(c, 1.2, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _MadaniFrame old) => old.gold != gold;
}

/// A hairline and nothing else: the quiet page lets the words carry it.
class _QuietFrame extends CustomPainter {
  final Color line;
  _QuietFrame(this.line);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = line.withValues(alpha: 0.55);
    canvas.drawRect(Rect.fromLTWH(14, 14, size.width - 28, size.height - 28), p);
  }

  @override
  bool shouldRepaint(covariant _QuietFrame old) => old.line != line;
}

/// A wide coloured band around the page: the other tradition, not gold on cream.
class _BandFrame extends CustomPainter {
  final Color band;
  final Color paper;
  _BandFrame(this.band, this.paper);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(0, 0, size.width, size.height);
    final outer = RRect.fromRectAndRadius(r, const Radius.circular(4));
    canvas.drawRRect(outer, Paint()..color = band);
    // Cream window inside the band.
    final innerRect = Rect.fromLTWH(14, 14, size.width - 28, size.height - 28);
    canvas.drawRRect(RRect.fromRectAndRadius(innerRect, const Radius.circular(2)),
        Paint()..color = paper);
    // A copper hairline where the band meets the page.
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            innerRect.deflate(4), const Radius.circular(2)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = const Color(0xFFB4703A).withValues(alpha: 0.85));
    // Small copper studs in the band.
    final stud = Paint()..color = const Color(0xFFB4703A).withValues(alpha: 0.9);
    for (final c in [
      Offset(7, 7),
      Offset(size.width - 7, 7),
      Offset(7, size.height - 7),
      Offset(size.width - 7, size.height - 7),
    ]) {
      canvas.drawCircle(c, 2.2, stud);
    }
  }

  @override
  bool shouldRepaint(covariant _BandFrame old) => old.band != band || old.paper != paper;
}

/// Heavy arabesque: a burgundy band, gold rules, and a vine curled into each corner.
class _OrnateFrame extends CustomPainter {
  final Color gold;
  final Color burgundy;
  final Color paper;
  _OrnateFrame(this.gold, this.burgundy, this.paper);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(0, 0, size.width, size.height), const Radius.circular(3)),
        Paint()..color = burgundy);
    final window = Rect.fromLTWH(16, 16, size.width - 32, size.height - 32);
    canvas.drawRect(window, Paint()..color = paper);

    final goldRule = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = gold;
    final thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = gold.withValues(alpha: 0.7);
    canvas.drawRect(window.deflate(1), goldRule);
    canvas.drawRect(window.deflate(5), thin);

    // The arabesque corner: three nested quarter curls with a leaf on each.
    for (final corner in [0, 1, 2, 3]) {
      canvas.save();
      switch (corner) {
        case 0:
          canvas.translate(0, 0);
          break;
        case 1:
          canvas.translate(size.width, 0);
          canvas.scale(-1, 1);
          break;
        case 2:
          canvas.translate(0, size.height);
          canvas.scale(1, -1);
          break;
        case 3:
          canvas.translate(size.width, size.height);
          canvas.scale(-1, -1);
          break;
      }
      _corner(canvas);
      canvas.restore();
    }
  }

  void _corner(Canvas canvas) {
    final vine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = gold.withValues(alpha: 0.95);
    final leaf = Paint()..color = gold.withValues(alpha: 0.75);
    for (var i = 0; i < 4; i++) {
      final r = 26.0 + i * 11;
      final rect = Rect.fromLTWH(16, 16, r, r);
      canvas.drawArc(rect, 0, math.pi / 2, false, vine);
      final a = math.pi / 4;
      final c = Offset(16 + r * math.cos(a), 16 + r * math.sin(a));
      canvas.drawCircle(c, 1.6 + i * 0.4, leaf);
    }
    // Hanging leaves where the arcs meet the straight rules.
    for (final off in [56.0, 74.0]) {
      final p = Path()
        ..moveTo(16, 16 + off)
        ..quadraticBezierTo(22, 16 + off - 12, 16, 16 + off - 22)
        ..quadraticBezierTo(10, 16 + off - 12, 16, 16 + off)
        ..close();
      canvas.drawPath(p, leaf);
      final q = Path()
        ..moveTo(16 + off, 16)
        ..quadraticBezierTo(16 + off - 12, 22, 16 + off - 22, 16)
        ..quadraticBezierTo(16 + off - 12, 10, 16 + off, 16)
        ..close();
      canvas.drawPath(q, leaf);
    }
  }

  @override
  bool shouldRepaint(covariant _OrnateFrame old) =>
      old.gold != gold || old.burgundy != burgundy || old.paper != paper;
}

/// The pointed header of the ornamented page: an arch with a gold keel.
class _ArchPainter extends CustomPainter {
  final Color gold;
  final Color burgundy;
  _ArchPainter(this.gold, this.burgundy);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * 0.62;
    final left = (size.width - w) / 2;
    final path = Path()
      ..moveTo(left, size.height)
      ..lineTo(left, size.height * 0.55)
      ..quadraticBezierTo(size.width / 2, -size.height * 0.35, left + w, size.height * 0.55)
      ..lineTo(left + w, size.height)
      ..close();
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = gold);
    canvas.drawPath(
        path,
        Paint()..color = burgundy.withValues(alpha: 0.07));
    // A chain of dots along the arch itself, the way a printed head is dotted.
    final dot = Paint()..color = gold.withValues(alpha: 0.75);
    for (var i = 1; i < 12; i++) {
      final u = i / 12;
      canvas.drawCircle(Offset(left + w * u, _archY(u, size, left, w) - 5), 1.2, dot);
    }
  }

  double _archY(double u, Size size, double left, double w) {
    final p0 = size.height * 0.55;
    final p1 = -size.height * 0.35;
    final p2 = size.height * 0.55;
    return (1 - u) * (1 - u) * p0 + 2 * u * (1 - u) * p1 + u * u * p2;
  }

  @override
  bool shouldRepaint(covariant _ArchPainter old) => old.gold != gold;
}

/// Twelve-point star behind the ayah number on the ornamented page.
class _StarPainter extends CustomPainter {
  final Color gold;
  _StarPainter(this.gold);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final p = Path();
    for (var i = 0; i < 24; i++) {
      final a = (math.pi / 12) * i - math.pi / 2;
      final rr = i.isEven ? r : r * 0.72;
      final pt = Offset(c.dx + rr * math.cos(a), c.dy + rr * math.sin(a));
      if (i == 0) {
        p.moveTo(pt.dx, pt.dy);
      } else {
        p.lineTo(pt.dx, pt.dy);
      }
    }
    p.close();
    canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7
          ..color = gold.withValues(alpha: 0.85));
  }

  @override
  bool shouldRepaint(covariant _StarPainter old) => old.gold != gold;
}

class _OrnPainter extends CustomPainter {
  final Color gold;
  _OrnPainter(this.gold);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = gold.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final cx = size.width / 2, cy = size.height / 2;
    canvas.drawLine(Offset(0, cy), Offset(cx - 5, cy), p);
    canvas.drawLine(Offset(cx + 5, cy), Offset(size.width, cy), p);
    canvas.drawPath(_diamond(Offset(cx, cy), 4), p);
  }

  @override
  bool shouldRepaint(covariant _OrnPainter old) => old.gold != gold;
}

class _FlourishPainter extends CustomPainter {
  final Color burgundy;
  final Color gold;
  _FlourishPainter(this.burgundy, this.gold);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = burgundy.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final cy = size.height / 2;
    canvas.drawLine(Offset(0, cy), Offset(size.width * 0.4, cy), p);
    canvas.drawLine(Offset(size.width * 0.6, cy), Offset(size.width, cy), p);
    canvas.drawPath(_diamond(Offset(size.width * 0.5, cy), 3.6), p);
    canvas.drawCircle(Offset(size.width * 0.5, cy), 1.1, Paint()..color = gold);
  }

  @override
  bool shouldRepaint(covariant _FlourishPainter old) => old.burgundy != burgundy;
}

Path _diamond(Offset c, double r) => Path()
  ..moveTo(c.dx, c.dy - r)
  ..lineTo(c.dx + r, c.dy)
  ..lineTo(c.dx, c.dy + r)
  ..lineTo(c.dx - r, c.dy)
  ..close();
