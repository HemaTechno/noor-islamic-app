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
