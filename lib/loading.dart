import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'motion.dart';

import 'theme.dart';

/// The app's own loading state: a gold arc sweeping a quiet ring, with an optional label and a
/// determinate value when there is real progress to show. Used instead of a bare spinner.
class BaseeraLoading extends StatefulWidget {
  final AppTheme t;
  final String? label;
  /// 0..1 for a real progress value; null for an indeterminate sweep.
  final double? progress;
  final double size;
  const BaseeraLoading({super.key, required this.t, this.label, this.progress, this.size = 44});

  @override
  State<BaseeraLoading> createState() => _BaseeraLoadingState();
}

class _BaseeraLoadingState extends State<BaseeraLoading> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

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
    final label = widget.label;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: widget.size,
            height: widget.size,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => CustomPaint(
                painter: _RingPainter(t.gold, _c.value, widget.progress),
              ),
            ),
          ),
          if (label != null) ...[
            const SizedBox(height: 10),
            Text(label, style: TextStyle(color: t.muted, fontSize: 12.5)),
          ],
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final Color color;
  final double p;
  final double? value;
  _RingPainter(this.color, this.p, this.value);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final centre = Offset(r, r);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = color.withValues(alpha: 0.14);
    canvas.drawCircle(centre, r - 2, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.9);
    final rect = Rect.fromCircle(center: centre, radius: r - 2);
    if (value != null) {
      canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * value!.clamp(0.0, 1.0), false, arc);
    } else {
      canvas.drawArc(rect, p * 2 * math.pi, math.pi * 0.62, false, arc);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.p != p || old.value != value || old.color != color;
}
