import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../icons.dart';
import '../mushaf_lines.dart';
import '../theme.dart';
import '../util.dart';

/// Three whole-screen directions for the surah player, drawn with the same data the real
/// player has. They are sketches for a decision, not the shipped screen: once one is picked,
/// the playback wiring moves into it.

class PlayerData {
  final String surahName;
  final String reciterName;
  final String ayahText;
  final int ayahIndex;
  final int ayahCount;
  final int wordIndex;
  final double progress;
  final String elapsed;
  final String remaining;
  /// The printed page the ayah sits on, when the direction draws the mushaf itself.
  final List<MushafLine> page;
  final int pageNumber;
  final int highlightSurah;

  const PlayerData({
    required this.surahName,
    required this.reciterName,
    required this.ayahText,
    required this.ayahIndex,
    required this.ayahCount,
    required this.wordIndex,
    required this.progress,
    required this.elapsed,
    required this.remaining,
    this.page = const [],
    this.pageNumber = 0,
    this.highlightSurah = 1,
  });
}

/// The ayah with the word being read carrying the gold.
Widget wordsOf(PlayerData d, Color ink, Color gold, double size,
    {TextAlign align = TextAlign.center, double height = 1.9, int? maxLines}) {
  final words = d.ayahText.split(RegExp(r'\s+'));
  return Directionality(
    textDirection: TextDirection.rtl,
    child: Text.rich(
      TextSpan(children: [
        for (var i = 0; i < words.length; i++)
          TextSpan(
            text: '${words[i]} ',
            style: i == d.wordIndex
                ? TextStyle(
                    color: gold,
                    shadows: [Shadow(color: gold.withValues(alpha: 0.45), blurRadius: 12)],
                  )
                : null,
          ),
      ]),
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
      style: TextStyle(fontFamily: 'AmiriQuran', color: ink, fontSize: size, height: height),
    ),
  );
}

Widget _round(Widget child, AppTheme t, {double size = 44}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: t.tabBg,
        border: Border.all(color: t.glassBorder),
      ),
      child: Center(child: child),
    );

/// ١ — المصحف: الشاشة ورق مصحف، والآية متسطّرة من أولها لآخرها، والتحكم شريط رفيع تحت.
class PlayerDesignPage extends StatelessWidget {
  final AppTheme t;
  final PlayerData d;
  const PlayerDesignPage({super.key, required this.t, required this.d});

  @override
  Widget build(BuildContext context) {
    final paper = Color.lerp(
        t.light ? const Color(0xFFF8F2E1) : const Color(0xFF101A16), t.bgTop, t.light ? 0.16 : 0.34)!;
    final ink = t.light ? const Color(0xFF1B1A14) : const Color(0xFFEFE9D6);
    return Container(
      color: paper,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    _round(AppIcon('chevD', size: 18, color: t.text), t),
                    const Spacer(),
                    Column(
                      children: [
                        Text(d.reciterName,
                            style: TextStyle(
                                fontFamily: 'Amiri', fontWeight: FontWeight.w700, color: t.gold, fontSize: 22)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                              'آية ${ar('${d.ayahIndex}')} من ${ar('${d.ayahCount}')}',
                              maxLines: 1,
                              style:
                                  TextStyle(fontFamily: 'UI', color: t.muted, fontSize: 11)),
                        ),
                      ],
                    ),
                    const Spacer(),
                    _round(AppIcon('download', size: 18, color: t.text), t),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(height: 1, color: t.gold.withValues(alpha: 0.45)),
            const SizedBox(height: 2),
            Container(height: 0.6, color: t.gold.withValues(alpha: 0.2)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
                child: Column(
                  children: [
                    Expanded(
                      child: d.page.isEmpty
                          ? Align(
                              alignment: Alignment.topCenter,
                              child: wordsOf(d, ink, t.gold, 31,
                                  align: TextAlign.justify, height: 2.05),
                            )
                          : _printedPage(context, ink),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: d.progress,
                      minHeight: 3,
                      backgroundColor: ink.withValues(alpha: 0.12),
                      valueColor: AlwaysStoppedAnimation(t.gold),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: [
                        Text(d.elapsed,
                            style: TextStyle(
                                fontFamily: 'UI',
                                color: t.muted,
                                fontSize: 11,
                                fontFeatures: const [FontFeature.tabularFigures()])),
                        const Spacer(),
                        Text(d.remaining,
                            style: TextStyle(
                                fontFamily: 'UI',
                                color: t.muted,
                                fontSize: 11,
                                fontFeatures: const [FontFeature.tabularFigures()])),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _round(AppIcon('share', size: 17, color: t.text), t, size: 40),
                    _round(AppIcon('skipNext', size: 17, color: t.text), t, size: 40),
                    _round(AppIcon('play', size: 24, color: t.gold), t, size: 52),
                    _round(AppIcon('skipPrev', size: 17, color: t.text), t, size: 40),
                    _round(AppIcon('repeat', size: 17, color: t.text), t, size: 40),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The surah's own page from the printed table, set edge to edge, with the ayah being
  /// read carrying the gold: the screen is a mushaf page, and the empty space is gone.
  Widget _printedPage(BuildContext context, Color ink) {
    return LayoutBuilder(builder: (ctx, box) {
      final base = 26.0;
      var widest = 0.0;
      for (final l in d.page) {
        if (!l.isText) continue;
        final w = _width(l.plain, base);
        if (w > widest) widest = w;
      }
      final byWidth = widest > 0 ? base * box.maxWidth / widest : base;
      // The page fills the screen in both directions: the width sets the size, and when the
      // fifteen lines are shorter than the sheet the height sets it instead.
      final rows = d.page.where((l) => l.t != 'h').length;
      final byHeight = rows > 0 ? box.maxHeight / (rows * 2.55) : byWidth;
      final fs = math.min(byWidth, byHeight).clamp(12.0, 40.0);
      return SingleChildScrollView(
        primary: false,
        padding: EdgeInsets.zero,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final l in d.page)
              if (l.t == 'h')
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 12),
                    decoration: BoxDecoration(
                      color: t.gold.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: t.gold.withValues(alpha: 0.55)),
                    ),
                    child: Text(l.x,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                            fontFamily: 'AmiriQuran', color: t.gold, fontSize: fs * 0.8)),
                  ),
                )
              else if (l.t == 'b')
                SizedBox(
                  height: fs * 2.1,
                  child: Center(
                    child: Text('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                        maxLines: 1,
                        style: TextStyle(
                            fontFamily: 'AmiriQuran', color: ink, fontSize: fs * 0.9)),
                  ),
                )
              else
                SizedBox(
                  height: fs * 2.55,
                  child: Text.rich(
                    TextSpan(children: [
                      for (final f in l.f)
                        if (f.text == null)
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Container(
                              width: fs * 0.8,
                              height: fs * 0.8,
                              margin: EdgeInsets.symmetric(horizontal: fs * 0.08),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: t.gold.withValues(alpha: 0.2),
                                border: Border.all(
                                    color: t.gold.withValues(alpha: 0.8), width: 0.8),
                              ),
                              child: Text('${f.ayah}',
                                  style: TextStyle(
                                      fontFamily: 'UI',
                                      fontSize: fs * 0.4,
                                      height: 1,
                                      color: t.gold)),
                            ),
                          )
                        else
                          TextSpan(
                            text: '${f.text} ',
                            style: f.surah == d.highlightSurah && f.ayah == d.ayahIndex
                                ? TextStyle(color: t.gold)
                                : null,
                          ),
                    ]),
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    maxLines: 1,
                    style: TextStyle(
                        fontFamily: 'AmiriQuran', color: ink, fontSize: fs, height: 1.4),
                  ),
                ),
          ],
          ),
        ),
      );
    });
  }

  double _width(String s, double fs) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(fontFamily: 'AmiriQuran', fontSize: fs, height: 1.2)),
      textDirection: TextDirection.rtl,
      maxLines: 1,
    )..layout();
    final w = tp.width;
    tp.dispose();
    return w;
  }
}

/// ٢ — الغلاف: نصف الشاشة الأول غلاف مرسوم بزخرفة إسلامية واسم السورة، وتحته النص على كارت واحد.
class PlayerDesignCover extends StatelessWidget {
  final AppTheme t;
  final PlayerData d;
  const PlayerDesignCover({super.key, required this.t, required this.d});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.bgTop, t.bgMid, t.bgBottom],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              flex: 5,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _StarField(gold: t.gold)),
                  ),
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            t.bgMid.withValues(alpha: 0.15),
                            t.bgMid.withValues(alpha: 0.85),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 12,
                    child: _round(AppIcon('chevD', size: 18, color: t.text), t),
                  ),
                  Align(
                    alignment: const Alignment(0, 0.28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(d.surahName,
                            style: TextStyle(
                                fontFamily: 'Amiri', fontWeight: FontWeight.w700,
                                color: t.gold,
                                fontSize: 40,
                                shadows: [
                                  Shadow(color: t.gold.withValues(alpha: 0.5), blurRadius: 22)
                                ])),
                        const SizedBox(height: 4),
                        Text(d.reciterName,
                            style: TextStyle(fontFamily: 'UI', color: t.muted, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Center(
                  child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(t.gold.withValues(alpha: 0.05), t.card),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: t.gold.withValues(alpha: 0.22)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      wordsOf(d, t.text, t.gold, 32),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                                'آية ${ar('${d.ayahIndex}')} من ${ar('${d.ayahCount}')}',
                                maxLines: 1,
                                style: TextStyle(
                                    fontFamily: 'UI', color: t.muted, fontSize: 12)),
                          ),
                          const Spacer(),
                          AppIcon('download', size: 16, color: t.gold),
                        ],
                      ),
                    ],
                  ),
                ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: t.tabBg,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: t.glassBorder),
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: [
                      Text(d.elapsed,
                          style: TextStyle(
                              fontFamily: 'UI',
                              color: t.muted,
                              fontSize: 11,
                              fontFeatures: const [FontFeature.tabularFigures()])),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: d.progress,
                            minHeight: 3,
                            backgroundColor: t.text.withValues(alpha: 0.12),
                            valueColor: AlwaysStoppedAnimation(t.gold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(d.remaining,
                          style: TextStyle(
                              fontFamily: 'UI',
                              color: t.muted,
                              fontSize: 11,
                              fontFeatures: const [FontFeature.tabularFigures()])),
                      const SizedBox(width: 12),
                      AppIcon('share', size: 17, color: t.text),
                      const SizedBox(width: 14),
                      AppIcon('skipPrev', size: 17, color: t.text),
                      const SizedBox(width: 10),
                      AppIcon('play', size: 22, color: t.gold),
                      const SizedBox(width: 10),
                      AppIcon('skipNext', size: 17, color: t.text),
                      const SizedBox(width: 14),
                      AppIcon('repeat', size: 17, color: t.text),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ٣ — بلا كارت: النص على الخلفية مباشرة، واسم السورة محفور وراه، ودايرة تقدم حوالين زر التشغيل.
class PlayerDesignImmersive extends StatelessWidget {
  final AppTheme t;
  final PlayerData d;

  /// التحكم ينزل لقاع الشاشة بدل ما يمشي مع الكلمات.
  final bool controlsAtBottom;
  const PlayerDesignImmersive(
      {super.key, required this.t, required this.d, this.controlsAtBottom = false});

  Widget _words(double h) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: h / 6, maxHeight: h / 4),
          child: Center(
            child: SingleChildScrollView(
              primary: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  wordsOf(d, t.text, t.gold, 34, height: 1.9),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                        'آية ${ar('${d.ayahIndex}')} من ${ar('${d.ayahCount}')}',
                        maxLines: 1,
                        style: TextStyle(fontFamily: 'UI', color: t.muted, fontSize: 13)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _controls() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _round(AppIcon('share', size: 17, color: t.text), t),
              const SizedBox(width: 26),
              SizedBox(
                width: 88,
                height: 88,
                child: CustomPaint(
                  painter: _Ring(progress: d.progress, gold: t.gold, track: t.text),
                  child: Center(
                    child: Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: t.gold,
                        boxShadow: [
                          BoxShadow(
                              color: t.gold.withValues(alpha: 0.45),
                              blurRadius: 26,
                              spreadRadius: 2),
                        ],
                      ),
                      child: Center(
                        child: AppIcon('play', size: 26, color: t.bgTop),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 26),
              _round(AppIcon('skipNext', size: 17, color: t.text), t),
            ],
          ),
          const SizedBox(height: 16),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(d.elapsed,
                    style: TextStyle(
                        fontFamily: 'UI',
                        color: t.muted,
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()])),
                const SizedBox(width: 10),
                AppIcon('repeat', size: 15, color: t.muted),
                const SizedBox(width: 10),
                Text(d.remaining,
                    style: TextStyle(
                        fontFamily: 'UI',
                        color: t.muted,
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()])),
              ],
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.bgTop, t.bgMid, t.bgBottom],
        ),
      ),
      child: Stack(
        children: [
          // The surah's name, cut into the background: the space behind the words is filled
          // without putting a single extra object on the screen.
          Positioned(
            left: 0,
            right: 0,
            top: h * 0.16,
            child: Center(
              child: Text(
                d.surahName,
                style: TextStyle(
                  fontFamily: 'Amiri', fontWeight: FontWeight.w700,
                  fontSize: 165,
                  height: 1,
                  color: t.gold.withValues(alpha: 0.06),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: [
                        _round(AppIcon('chevD', size: 18, color: t.text), t),
                        const Spacer(),
                        Column(
                          children: [
                            Text(d.surahName,
                                style: TextStyle(
                                    fontFamily: 'Amiri', fontWeight: FontWeight.w700, color: t.gold, fontSize: 24)),
                            Text(d.reciterName,
                                style:
                                    TextStyle(fontFamily: 'UI', color: t.muted, fontSize: 12)),
                          ],
                        ),
                        const Spacer(),
                        _round(AppIcon('download', size: 18, color: t.text), t),
                      ],
                    ),
                  ),
                ),
                // The words take about a quarter of the screen and no more: the block is
                // measured around the text itself, so a short ayah gets a small block and a
                // long one stops at the quarter instead of running down the page. In the
                // default the controls travel with the words; with [controlsAtBottom] they
                // sit on the bottom edge instead.
                Expanded(
                  child: controlsAtBottom
                      ? Column(
                          children: [
                            Expanded(child: Center(child: _words(h))),
                            _controls(),
                            const SizedBox(height: 26),
                          ],
                        )
                      : Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _words(h),
                              const SizedBox(height: 40),
                              _controls(),
                            ],
                          ),
                        ),
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A field of eight-point stars, the way a mushaf's margin is ruled.
class _StarField extends CustomPainter {
  final Color gold;
  _StarField({required this.gold});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = gold.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final p2 = Paint()
      ..color = gold.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    const step = 62.0;
    for (var y = -step; y < size.height + step; y += step) {
      for (var x = -step; x < size.width + step; x += step) {
        final cx = x + ((y / step).round().isEven ? 0 : step / 2);
        final r = step * 0.42;
        final path = Path();
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          final rr = i.isEven ? r : r * 0.45;
          final pt = Offset(cx + rr * math.cos(a), y + rr * math.sin(a));
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        canvas.drawPath(path, p);
        canvas.drawCircle(Offset(cx, y), r * 1.12, p2);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StarField old) => old.gold != gold;
}

class _Ring extends CustomPainter {
  final double progress;
  final Color gold;
  final Color track;
  _Ring({required this.progress, required this.gold, required this.track});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 2;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = track.withValues(alpha: 0.12)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        Paint()
          ..color = gold
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(covariant _Ring old) => old.progress != progress;
}
