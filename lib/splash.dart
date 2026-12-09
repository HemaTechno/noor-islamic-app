import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'motion.dart';

import 'theme.dart';

/// The app's own start-up screen: the logo breathing gently over a gold arc, shown while the
/// stored settings and the guide flag are read, instead of an empty frame.
class BaseeraSplash extends StatefulWidget {
  final AppTheme t;
  const BaseeraSplash({super.key, required this.t});

  @override
  State<BaseeraSplash> createState() => _BaseeraSplashState();
}

class _BaseeraSplashState extends State<BaseeraSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      if (_c.isAnimating) _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Center(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final p = _c.value;
          final breath = 1 + math.sin(p * 2 * math.pi) * 0.02;
          final glow = 0.16 + (math.sin(p * 2 * math.pi) + 1) * 0.06;
          // Two fifths of the screen width: the mark is the statement of this screen.
          final logo = MediaQuery.sizeOf(context).width * 0.40;
          final arc = logo * 0.20;
          return SizedBox(
            width: logo * 1.45,
            height: logo * 1.55,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // the soft glow behind the mark
                Container(
                  width: logo * 1.30,
                  height: logo * 1.30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      t.gold.withValues(alpha: glow),
                      t.gold.withValues(alpha: 0),
                    ]),
                  ),
                ),
                Transform.scale(
                  scale: breath,
                  child: Image.asset('assets/logo.png', width: logo, height: logo),
                ),
                Positioned(
                  bottom: logo * 0.10,
                  child: SizedBox(
                    width: arc,
                    height: arc,
                    child: CustomPaint(painter: _ArcPainter(t.gold, p)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  final Color color;
  final double p;
  _ArcPainter(this.color, this.p);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final rect = Rect.fromCircle(center: Offset(r, r), radius: r - 1.5);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color.withValues(alpha: 0.16);
    canvas.drawCircle(Offset(r, r), r - 1.5, base);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.85);
    canvas.drawArc(rect, p * 2 * math.pi, math.pi * 0.55, false, arc);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.p != p || old.color != color;
}
