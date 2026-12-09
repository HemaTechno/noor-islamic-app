import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'icons.dart';
import 'theme.dart';

/// The home-screen widget, drawn in Flutter at the widget's real dp size so it can be looked at
/// and reviewed before it is built into a RemoteViews layout. The native layout mirrors this
/// widget: same order, same type sizes, same five controls.
class NowWidgetPreview extends StatelessWidget {
  final AppTheme t;
  final double width;
  final double height;
  final String prayer;
  final String countdown;
  final String hijri;
  final String greg;
  final String place;
  final String reciter;
  final String surah;
  final bool playing;
  final bool big;

  /// The share of the interval that has passed since the previous prayer, 0..1: the arc
  /// beside the countdown. The native widget draws the same ring as a ProgressBar.
  final double progress;

  /// none = the card as shipped in 0.7.5; dark / light = the glass looks, where what is behind
  /// the widget shows through the card instead of the card being a solid block.
  final String glass;

  const NowWidgetPreview({
    super.key,
    required this.t,
    required this.width,
    required this.height,
    required this.prayer,
    required this.countdown,
    required this.hijri,
    required this.greg,
    required this.place,
    required this.reciter,
    required this.surah,
    this.playing = true,
    this.big = false,
    this.glass = 'none',
    this.progress = 0,
  });

  @override
  Widget build(BuildContext context) {
    final pad = big ? 14.0 : 10.0;
    final hero = big ? 92.0 : 44.0;
    final small = big ? 10.5 : 9.0;
    final glassing = glass != 'none';
    // These are the numbers the Android widget draws too (solid fill at this opacity plus a
    // hairline border); it cannot blur, so the preview must not blur either or the two disagree.
    final tint = glass == 'light' ? Colors.white : const Color(0xFF07100D);
    final fill = glass == 'light' ? 0.72 : 0.52;
    final line = glass == 'light' ? 0.90 : 0.22;
    // A frosted white card needs dark type; white on it disappears over a bright wallpaper.
    final heroText = glass == 'light' ? const Color(0xFF0E1A15) : Colors.white;
    final softText = glass == 'light' ? const Color(0xFF3B4A44) : Colors.white.withValues(alpha: 0.78);
    final nameText = glass == 'light' ? const Color(0xFF1D2C26) : Colors.white.withValues(alpha: 0.92);
    // Gold at its app tone is unreadable on a frosted white card over a bright wallpaper.
    final goldText = glass == 'light' ? const Color(0xFF7A5A12) : t.gold;

    Widget control(String icon, {double size = 18}) => SizedBox(
          width: (width - pad * 2) / 5,
          child: Center(child: AppIcon(icon, size: size, color: glassing ? heroText : t.text)),
        );

    final body = Stack(
      children: [
        // The calligraphy sits behind everything, soft enough that the numbers stay first.
        Positioned.fill(
          child: IgnorePointer(
            child: Align(
              alignment: const Alignment(0, -0.22),
              child: Opacity(
                opacity: glassing ? 0.05 : 0.055,
                child: Image.asset(
                  'assets/calligraphy_allah.png',
                  height: height * (big ? 0.34 : 0.58),
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(pad, pad, pad, pad + 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(prayer,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: TextStyle(
                      color: goldText, fontSize: small + 1, fontWeight: FontWeight.w600)),
              Expanded(
                child: Row(
                  children: [
                    // The interval arc, the same ring as the home card: track in the card's
                    // border colour, arc in the theme gold, stroke a tenth of the diameter.
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: CustomPaint(
                        painter: _ArcRing(t: t, progress: progress, light: glass == 'light'),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            countdown,
                      maxLines: 1,
                      // A countdown is a number: force LTR so the bidi algorithm never swaps
                      // the minutes and the seconds in an Arabic paragraph.
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: heroText,
                        fontSize: hero,
                        fontWeight: FontWeight.w700,
                        height: 1,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                      ),
                    ),
                  ],
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('$hijri · $greg · $place',
                    maxLines: 1, style: TextStyle(color: softText, fontSize: small)),
              ),
              SizedBox(height: big ? 6 : 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('$reciter · $surah',
                    maxLines: 1,
                    style: TextStyle(color: nameText, fontSize: small)),
              ),
              SizedBox(height: big ? 8 : 5),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  control('skipPrev'),
                  control('chevR'),
                  control(playing ? 'pause' : 'play', size: 22),
                  control('chevL'),
                  control('skipNext'),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: glassing
                      ? null
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [t.primary.withValues(alpha: 0.30), t.bgMid, t.bgBottom],
                        ),
                  color: glassing ? tint.withValues(alpha: fill) : null,
                  border: glassing
                      ? Border.all(color: Colors.white.withValues(alpha: line), width: 1)
                      : null,
                ),
              ),
            ),
            body,
          ],
        ),
      ),
    );
  }
}

/// A second look at the same widget, built the way the modular presets on the store do it:
/// solid tiles with one shape, a rail of player controls joined to the big tile by a notch,
/// and the five prayers as a row under it. Everything is a rectangle or a rounded rectangle,
/// so RemoteViews can draw it without blur.
class TilesWidgetPreview extends StatelessWidget {
  final AppTheme t;
  final double width;
  final double height;
  final String countdown;
  final String prayer;
  final String place;
  final String hijri;
  final String greg;
  final String reciter;
  final String surah;
  final List<({String name, String time, bool next})> times;

  /// true puts the control rail on the right (the start side in Arabic), false on the left.
  final bool railRight;

  const TilesWidgetPreview({
    super.key,
    required this.t,
    required this.width,
    required this.height,
    required this.countdown,
    required this.prayer,
    required this.place,
    required this.hijri,
    required this.greg,
    required this.reciter,
    required this.surah,
    required this.times,
    this.railRight = true,
  });

  @override
  Widget build(BuildContext context) {
    const railW = 54.0;
    const gap = 7.0;
    const rowH = 92.0;
    final mainW = width - railW - gap;
    final mainH = height - rowH - gap;
    // The tile colour: one solid tone, near black, faintly green. RemoteViews draws it as a
    // rounded-rect drawable with this alpha.
    final tileColor = const Color(0xFF0A0F0C);

    BoxDecoration deco(double r) => BoxDecoration(
          color: tileColor,
          borderRadius: BorderRadius.circular(r),
          border: Border.all(color: Colors.white.withValues(alpha: 0.055)),
        );

    Widget icon(String name, {double size = 19}) =>
        AppIcon(name, size: size, color: Colors.white.withValues(alpha: 0.92));

    final rail = Container(
      width: railW,
      height: mainH,
      decoration: deco(27),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          icon('skipPrev'),
          icon('chevR'),
          icon('pause', size: 23),
          icon('chevL'),
          icon('skipNext'),
        ],
      ),
    );

    final big = Container(
      width: mainW,
      height: mainH,
      decoration: deco(26),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(prayer, style: TextStyle(color: t.gold, fontSize: 12.5, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(place, style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 10.5)),
            ],
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(countdown,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 46,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      fontFeatures: [FontFeature.tabularFigures()],
                    )),
              ),
            ),
          ),
          // The big tile keeps the whole job the glass widget had: who is reciting, what is
          // playing, and which day it is.
          Text('$reciter · $surah',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.88),
                  fontSize: 11,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('$hijri · $greg',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 10)),
        ],
      ),
    );

    final row = Container(
      width: width,
      height: rowH,
      decoration: deco(26),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Row(
        children: [
          for (final e in times)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(e.name,
                      maxLines: 1,
                      style: TextStyle(
                          color: e.next ? t.gold : Colors.white.withValues(alpha: 0.55),
                          fontSize: 10.5,
                          fontWeight: e.next ? FontWeight.w700 : FontWeight.w400)),
                  const SizedBox(height: 5),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: e.next ? t.gold.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.05),
                      border: Border.all(
                          color: e.next ? t.gold.withValues(alpha: 0.8) : Colors.transparent),
                    ),
                    child: Center(
                      child: e.next
                          ? AppIcon('bell', size: 13, color: t.gold)
                          : Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(e.time,
                      textDirection: TextDirection.ltr,
                      maxLines: 1,
                      style: TextStyle(
                          color: e.next ? Colors.white : Colors.white.withValues(alpha: 0.75),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ],
              ),
            ),
        ],
      ),
    );

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          // The notch: a short bridge of the same colour across the gap, drawn behind both
          // tiles so they read as one shape instead of two boxes side by side.
          Positioned(
            top: 46,
            left: railRight ? mainW - 5 : railW - 5,
            child: Container(
              width: gap + 10,
              height: 34,
              decoration: BoxDecoration(
                color: tileColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Column(
            children: [
              Row(
                children: railRight
                    ? [big, const SizedBox(width: gap), rail]
                    : [rail, const SizedBox(width: gap), big],
              ),
              const SizedBox(height: gap),
              row,
            ],
          ),
        ],
      ),
    );
  }
}

/// The widget's interval arc: a ring that fills from the top as the next prayer comes closer,
/// drawn exactly like the ring on the home card (same colours, same tenth-of-the-diameter
/// stroke), so the widget and the card read as one design.
class _ArcRing extends CustomPainter {
  final AppTheme t;
  final double progress;
  final bool light;

  _ArcRing({required this.t, required this.progress, this.light = false});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - size.width / 20;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width / 10
        ..color = light ? const Color(0x33000000) : t.glassBorder,
    );
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * p,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width / 10
        ..strokeCap = StrokeCap.round
        ..color = light ? const Color(0xFF8A5F00) : t.gold,
    );
  }

  @override
  bool shouldRepaint(covariant _ArcRing old) =>
      old.progress != progress || old.t.id != t.id || old.light != light;
}
