import 'package:flutter/material.dart';

import '../mushaf_lines.dart';
import '../quran_full.dart';
import '../theme.dart';
import '../util.dart';

/// A mushaf page drawn the way the print sets it, with its paper, ink and frame taken from
/// the app theme: every theme gets a skin that belongs to it instead of a separate light or
/// dark mushaf switch.
class MushafSkin extends StatelessWidget {
  final AppTheme t;
  final int page;

  /// Base text size in the 360-wide design; the page scales it so the longest line reaches
  /// the frame.
  final double size;

  const MushafSkin({super.key, required this.t, required this.page, this.size = 19});

  /// The paper: warm cream on the light theme, a warm dark sheet on every dark theme, so the
  /// page still reads as paper but sits inside the theme instead of fighting it.
  Color get paper => t.light
      ? const Color(0xFFFBF6EA)
      : Color.lerp(t.bgBottom, const Color(0xFFEFE3C6), 0.22)!;

  Color get ink => t.light
      ? const Color(0xFF241F17)
      : Color.lerp(t.text, const Color(0xFFF3E9D2), 0.45)!;

  Color get gold => t.light ? Color.lerp(t.gold, const Color(0xFF8A6A24), 0.35)! : t.gold;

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
        color: paper,
        child: LayoutBuilder(builder: (ctx, box) {
          const pad = 22.0;
          final w = box.maxWidth - pad * 2 - 18;
          final h = box.maxHeight - pad * 2 - 18;
          return CustomPaint(
            painter: _FramePainter(gold: gold, dark: !t.light),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(pad + 9, pad + 9, pad + 9, pad + 9),
              child: rows.isEmpty
                  ? const SizedBox.shrink()
                  : _page(rows, w, h),
            ),
          );
        }),
      ),
    );
  }

  Widget _page(List<MushafLine> rows, double w, double h) {
    // One size for the whole page, the way the press sets it: the longest line decides it.
    var widest = 0.0;
    for (final l in rows) {
      if (!l.isText) continue;
      final m = _measure(l.plain, size);
      if (m > widest) widest = m;
    }
    final fs = widest > 0 ? (size * w / widest).clamp(size * 0.55, size * 1.6) : size;

    final head = _head(rows, fs);
    final headH = fs * 2.5;
    final bodyH = (h - headH - fs * 1.9).clamp(0.0, double.infinity);
    final lineH = (bodyH / rows.length).clamp(0.0, fs * 2.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: headH, child: head),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final l in rows)
                SizedBox(
                  height: lineH,
                  child: Center(
                    child: l.t == 'h'
                        ? _band(fs)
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
        SizedBox(height: fs * 1.9, child: _foot(fs)),
      ],
    );
  }

  /// Juz on one edge, the surah cartouche in the middle, the page's first surah named once.
  Widget _head(List<MushafLine> rows, double fs) {
    // The page's surah: the band when one starts here, otherwise the surah of the first ayah
    // that runs on this page, so the cartouche always names what the reader is looking at.
    final band = rows.where((l) => l.t == 'h').toList();
    String title = band.isNotEmpty ? band.first.x : '';
    if (title.isEmpty) {
      for (final l in rows) {
        final f = l.f.where((e) => e.text != null).toList();
        if (f.isNotEmpty) {
          final n = f.first.surah;
          title = n >= 1 && n <= Quran.surahs.length ? 'سورة ${Quran.surahs[n - 1].shortName}' : '';
          break;
        }
      }
    }
    return Row(
      children: [
        Text('الجزء ${ar('${_juzOf(page)}')}',
            style: TextStyle(fontFamily: 'UI', fontSize: fs * 0.62, color: gold)),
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
                            border: Border.all(color: gold.withValues(alpha: 0.85), width: 1),
                            borderRadius: BorderRadius.circular(fs * 0.4),
                          ),
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontFamily: 'Amiri',
                                fontWeight: FontWeight.w700,
                                color: gold,
                                fontSize: fs * 0.92,
                                height: 1.5),
                          ),
                        ),
                      ),
                      _ornament(fs),
                    ],
                  ),
          ),
        ),
        Text('صفحة ${ar('$page')}',
            style: TextStyle(fontFamily: 'UI', fontSize: fs * 0.62, color: gold)),
      ],
    );
  }

  Widget _foot(double fs) => Center(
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
                      color: gold)),
            ),
            _ornament(fs),
          ],
        ),
      );

  /// A small diamond with a dot: the page furniture, kept quiet so the words stay the hero.
  Widget _ornament(double fs) => SizedBox(
        width: fs * 1.5,
        height: fs * 0.9,
        child: CustomPaint(painter: _OrnPainter(gold)),
      );

  /// The surah band slot keeps its line, drawn as a quiet gold rule: the surah is already
  /// named in the cartouche at the top of the page, so the words are not repeated.
  Widget _band(double fs) => Center(
        child: _ornament(fs * 1.3),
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
    return Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      style: TextStyle(fontFamily: 'AmiriQuran', color: ink, fontSize: fs, height: 1.35),
    );
  }

  /// The ayah number as the print draws it: a small gold rosette sitting on the line.
  Widget _rosette(int n, double fs) {
    final d = fs * 0.78;
    return Container(
      width: d,
      height: d,
      margin: EdgeInsets.symmetric(horizontal: fs * 0.12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: gold.withValues(alpha: t.light ? 0.10 : 0.16),
        border: Border.all(color: gold.withValues(alpha: 0.8), width: 0.9),
      ),
      child: Text(ar('$n'),
          style: TextStyle(
              fontFamily: 'UI',
              fontSize: fs * 0.4,
              height: 1,
              fontWeight: FontWeight.w600,
              color: gold)),
    );
  }

  static int _juzOf(int page) => ((page - 1) ~/ 20) + 1;
}

/// The double frame with an ornamented corner on each side.
class _FramePainter extends CustomPainter {
  final Color gold;
  final bool dark;
  _FramePainter({required this.gold, required this.dark});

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
    final r1 = RRect.fromRectAndRadius(
        Rect.fromLTWH(8, 8, size.width - 16, size.height - 16), const Radius.circular(6));
    final r2 = RRect.fromRectAndRadius(
        Rect.fromLTWH(15, 15, size.width - 30, size.height - 30), const Radius.circular(4));
    canvas.drawRRect(r1, outer);
    canvas.drawRRect(r2, inner);

    // A diamond in each corner, sitting in the band between the two rules.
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
      final p = Path()
        ..moveTo(c.dx, c.dy - 5.5)
        ..lineTo(c.dx + 5.5, c.dy)
        ..lineTo(c.dx, c.dy + 5.5)
        ..lineTo(c.dx - 5.5, c.dy)
        ..close();
      canvas.drawPath(p, diamond);
      canvas.drawCircle(c, 1.2, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.gold != gold || old.dark != dark;
}

/// Diamond, line, dot, line: the little separator used around the page furniture.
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
    final d = Path()
      ..moveTo(cx, cy - 4)
      ..lineTo(cx + 4, cy)
      ..lineTo(cx, cy + 4)
      ..lineTo(cx - 4, cy)
      ..close();
    canvas.drawPath(d, p);
  }

  @override
  bool shouldRepaint(covariant _OrnPainter old) => old.gold != gold;
}
