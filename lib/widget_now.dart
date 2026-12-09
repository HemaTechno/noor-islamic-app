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
  });

  @override
  Widget build(BuildContext context) {
    final pad = big ? 14.0 : 10.0;
    final hero = big ? 92.0 : 44.0;
    final small = big ? 10.5 : 9.0;
    Widget control(String icon, {double size = 18}) => SizedBox(
          width: (width - pad * 2) / 5,
          child: Center(child: AppIcon(icon, size: size, color: t.text)),
        );

    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [t.primary.withValues(alpha: 0.30), t.bgMid, t.bgBottom],
            ),
          ),
          child: Stack(
            children: [
              // The calligraphy sits behind everything, soft enough that the numbers stay first.
              Positioned.fill(
                child: IgnorePointer(
                  child: Align(
                    alignment: const Alignment(0, -0.22),
                    child: Opacity(
                      opacity: 0.055,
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
                            color: t.gold, fontSize: small + 1, fontWeight: FontWeight.w600)),
                    Expanded(
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            countdown,
                            maxLines: 1,
                            // A countdown is a number: force LTR so the bidi algorithm never
                            // swaps the minutes and the seconds in an Arabic paragraph.
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              color: t.text,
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
                          maxLines: 1,
                          style: TextStyle(color: t.muted, fontSize: small)),
                    ),
                    SizedBox(height: big ? 6 : 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('$reciter · $surah',
                          maxLines: 1,
                          style: TextStyle(color: t.text.withValues(alpha: 0.75), fontSize: small)),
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
          ),
        ),
      ),
    );
  }
}
