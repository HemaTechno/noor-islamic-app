import 'package:flutter/material.dart';

/// The phone's own "remove animations" switch (Android: إزالة الرسوم المتحركة).
/// Everything decorative stands still when it is on. Nothing that carries meaning
/// depends on motion, so switching it on never hides information.
bool reduceMotion(BuildContext c) {
  try {
    return MediaQuery.maybeOf(c)?.disableAnimations ?? false;
  } catch (_) {
    return false;
  }
}

/// The motion language of ui-moments, ported to Flutter: numbers roll, checks draw
/// themselves, switches settle with a spring, progress rises like a tide.
class RollingNumber extends StatelessWidget {
  final String text;
  final TextStyle style;
  final Duration duration;
  const RollingNumber(this.text, {super.key, required this.style, this.duration = const Duration(milliseconds: 230)});

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.55), end: Offset.zero).animate(anim),
          child: FadeTransition(opacity: anim, child: child),
        ),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.center,
          children: [...previous, if (current != null) current],
        ),
        child: Text(text, key: ValueKey(text), style: style),
      ),
    );
  }
}

/// A check that is drawn, not switched on.
class StrokeCheck extends StatefulWidget {
  final double size;
  final Color color;
  final double strokeWidth;
  final bool value;
  final Duration duration;
  const StrokeCheck({
    super.key,
    this.size = 16,
    required this.color,
    this.strokeWidth = 2.6,
    this.value = true,
    this.duration = const Duration(milliseconds: 420),
  });

  @override
  State<StrokeCheck> createState() => _StrokeCheckState();
}

class _StrokeCheckState extends State<StrokeCheck> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.value ? 1 : 0,
  );

  @override
  void didUpdateWidget(covariant StrokeCheck old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value) {
      widget.value ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(
        size: Size(widget.size, widget.size),
        painter: _CheckPainter(_c.value, widget.color, widget.strokeWidth),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  final double t;
  final Color color;
  final double stroke;
  _CheckPainter(this.t, this.color, this.stroke);

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.16, h * 0.52)
      ..lineTo(w * 0.42, h * 0.78)
      ..lineTo(w * 0.86, h * 0.24);
    final m = path.computeMetrics().first;
    canvas.drawPath(m.extractPath(0, m.length * Curves.easeOutCubic.transform(t)), p);
  }

  @override
  bool shouldRepaint(covariant _CheckPainter old) => old.t != t || old.color != color;
}

/// Ink switch: the thumb travels and settles with a spring, the track fills behind it.
class InkSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChange;
  final Color color;
  final Color track;
  final double width;
  final double height;
  const InkSwitch({
    super.key,
    required this.value,
    this.onChange,
    required this.color,
    required this.track,
    this.width = 50,
    this.height = 30,
  });

  @override
  Widget build(BuildContext context) {
    final travel = width - height;
    return GestureDetector(
      onTap: onChange == null ? null : () => onChange!(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: width,
        height: height,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? color.withValues(alpha: 0.28) : track,
          borderRadius: BorderRadius.circular(height),
          border: Border.all(color: value ? color.withValues(alpha: 0.6) : Colors.white12),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutBack,
          alignment: value ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(
            width: height - 6,
            height: height - 6,
            decoration: BoxDecoration(
              color: value ? color : Colors.white70,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

/// Progress that rises like a tide instead of jumping.
class TideBar extends StatelessWidget {
  final double progress;
  final double height;
  final Color color;
  final Color trackColor;
  const TideBar({
    super.key,
    required this.progress,
    required this.color,
    required this.trackColor,
    this.height = 6,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: trackColor,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => FractionallySizedBox(
            alignment: Alignment.centerRight,
            widthFactor: v,
            child: Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Press feedback: the surface gives a little under the finger and springs back.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Pressable({super.key, required this.child, this.onTap});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _down = false),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.975 : 1,
        duration: Duration(milliseconds: _down ? 90 : 220),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Entrance motion: the child fades in and lifts a few pixels, a beat after the one before it.
/// Driven by one controller with an interval, so no timers are left behind in tests.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  final double lift;
  const FadeSlideIn({super.key, required this.child, this.index = 0, this.lift = 14});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  static const _base = 420;
  static const _gap = 70;
  late final int _total = _base + _gap * widget.index;
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(milliseconds: _total));
  late final Animation<double> _a = CurvedAnimation(
    parent: _c,
    curve: Interval((_gap * widget.index) / _total, 1, curve: Curves.easeOutCubic),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (context, child) => Opacity(
          opacity: _a.value,
          child: Transform.translate(offset: Offset(0, (1 - _a.value) * widget.lift), child: child),
        ),
        child: widget.child,
      );
}
