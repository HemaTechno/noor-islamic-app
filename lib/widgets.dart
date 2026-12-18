import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import 'icons.dart';
import 'motion.dart';
import 'theme.dart';
import 'util.dart';

/// One continuous background behind every screen and both bars: three soft radial
/// glows over the theme's top colour, exactly like the app on `main`.
class AppBackground extends StatelessWidget {
  final AppTheme t;
  final Widget child;
  const AppBackground({super.key, required this.t, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: t.bgTop,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _GlowPainter(t)),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  final AppTheme t;
  _GlowPainter(this.t);

  void _glow(Canvas c, Size s, Color color, double cx, double cy, double rx, double ry, double opacity) {
    if (opacity <= 0) return;
    final rect = Rect.fromCenter(center: Offset(s.width * cx, s.height * cy), width: s.width * rx, height: s.height * ry);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color.withValues(alpha: color.a * opacity), color.withValues(alpha: 0)],
      ).createShader(rect);
    c.drawRect(rect, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _glow(canvas, size, t.orb1, 0.0, 0.1, 2.0, 0.8, 1);
    _glow(canvas, size, t.orb2, 0.75, 0.85, 1.3, 0.6, 0.5);
    _glow(canvas, size, t.orb3, 0.75, 0.35, 1.1, 0.4, 0.18);
  }

  @override
  bool shouldRepaint(covariant _GlowPainter old) => old.t.id != t.id;
}

/// Frosted glass card: translucent fill, bright top edge, soft sheen.
class Glass extends StatelessWidget {
  final AppTheme t;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool strong;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  const Glass({
    super.key,
    required this.t,
    required this.child,
    this.padding = const EdgeInsets.all(ds.pad),
    this.strong = false,
    this.onTap,
    this.color,
    this.radius = ds.radius,
  });

  @override
  Widget build(BuildContext context) {
    final base = color ?? (strong ? t.glassStrong : t.card);
    final body = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            Color.alphaBlend(Colors.white.withValues(alpha: t.light ? 0.5 : 0.07), base),
            base,
            Color.alphaBlend(Colors.black.withValues(alpha: t.light ? 0.02 : 0.10), base),
          ],
          stops: const [0, 0.45, 1],
        ),
        border: Border.all(color: t.glassBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: t.light ? 0.06 : 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: CustomPaint(
        foregroundPainter: _RimPainter(
          radius: radius,
          light: t.light,
          strength: strong ? 1.0 : 0.75,
        ),
        painter: _SheenPainter(Colors.white.withValues(alpha: t.light ? 0.7 : 0.10)),
        child: Padding(padding: padding, child: child),
      ),
    );
    if (onTap == null) return body;
    // Every tappable surface answers the finger the same way.
    return Pressable(onTap: onTap, child: body);
  }
}

class AppTitle extends StatelessWidget {
  final String text;
  final String? icon;
  final AppTheme t;
  const AppTitle(this.text, {super.key, this.icon, required this.t});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: t.text, fontSize: 30, fontWeight: FontWeight.w700, height: 1.15),
            ),
          ),
          if (icon != null) ...[
            const SizedBox(width: 12),
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: t.glass,
                shape: BoxShape.circle,
                border: Border.all(color: t.glassBorder),
              ),
              child: Center(child: AppIcon(icon!, size: 22, color: t.gold)),
            ),
          ],
        ],
      ),
    );
  }
}

class Section extends StatelessWidget {
  final String text;
  final String? icon;
  final AppTheme t;
  const Section(this.text, {super.key, this.icon, required this.t});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8, right: 4),
      child: Row(
        children: [
          Text(text, style: TextStyle(color: t.muted, fontSize: 14)),
          if (icon != null) ...[
            const SizedBox(width: 8),
            AppIcon(icon!, size: 16, color: t.gold),
          ],
        ],
      ),
    );
  }
}

class Chip2 extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;
  final AppTheme t;
  const Chip2(this.label, {super.key, required this.t, this.on = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: on ? t.primary.withValues(alpha: 0.25) : t.glass,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? t.primary : t.glassBorder),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: on ? t.gold : t.text,
            fontSize: 14,
            fontWeight: on ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class ToggleRow extends StatelessWidget {
  final String label;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChange;
  final String? icon;
  final AppTheme t;
  const ToggleRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChange,
    required this.t,
    this.sub,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          InkSwitch(value: value, onChange: onChange, color: t.primary, track: t.text.withValues(alpha: 0.14)),
          if (icon != null) ...[
            const SizedBox(width: 10),
            AppIcon(icon!, size: 20, color: t.gold),
          ],
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(label, style: TextStyle(color: t.text, fontSize: 16)),
                if (sub != null && sub!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(sub!,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(color: t.muted, fontSize: 12)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AppStepper extends StatelessWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChange;
  final int min;
  final int max;
  final int step;
  final String Function(int)? fmt;
  final AppTheme t;
  const AppStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChange,
    required this.t,
    required this.min,
    required this.max,
    this.step = 1,
    this.fmt,
  });

  @override
  Widget build(BuildContext context) {
    int clamp(int v) => v < min ? min : (v > max ? max : v);
    // The circle stays 34 so the row keeps its shape; the tap area is 44.
    Widget btn(String icon, VoidCallback tap) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: t.glassBorder),
                ),
                child: Center(child: AppIcon(icon, size: 16, color: t.text)),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          btn('minus', () => onChange(clamp(value - step))),
          SizedBox(
            width: 62,
            child: Center(
              child: Text(
                fmt?.call(value) ?? ar(value),
                style: TextStyle(
                  color: t.gold,
                  fontSize: 16,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          btn('plus', () => onChange(clamp(value + step))),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, textAlign: TextAlign.right, style: TextStyle(color: t.text, fontSize: 16)),
          ),
        ],
      ),
    );
  }
}

class Segmented extends StatelessWidget {
  final List<({String id, String label, String? icon})> items;
  final String value;
  final ValueChanged<String> onChange;
  final AppTheme t;
  const Segmented({super.key, required this.items, required this.value, required this.onChange, required this.t});

  @override
  Widget build(BuildContext context) {
    final compact = items.length > 3;
    return Container(
      padding: const EdgeInsets.all(4),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: t.glass,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: t.glassBorder),
      ),
      child: Row(
        children: [
          for (final i in items)
            Expanded(
              child: GestureDetector(
                onTap: () => onChange(i.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                  decoration: BoxDecoration(
                    color: value == i.id ? t.primary.withValues(alpha: 0.25) : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: value == i.id ? t.primary.withValues(alpha: 0.53) : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (i.icon != null && !compact) ...[
                        AppIcon(i.icon!, size: 15, color: value == i.id ? t.text : t.muted),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          i.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: value == i.id ? t.gold : t.muted,
                            fontSize: compact ? 12.5 : 14.5,
                            fontWeight: value == i.id ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The per-section bar: a frosted pill at the top with icon over a short label.
class Sidebar extends StatelessWidget {
  final List<({String id, String label, String icon})> items;
  final String value;
  final ValueChanged<String> onChange;
  final AppTheme t;
  const Sidebar({super.key, required this.items, required this.value, required this.onChange, required this.t});

  Widget _item(({String id, String label, String icon}) i) {
    final on = value == i.id;
    return GestureDetector(
      onTap: () => onChange(i.id),
      child: Container(
        decoration: BoxDecoration(
          color: on ? t.primary.withValues(alpha: 0.33) : Colors.transparent,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(
            color: on ? t.primary.withValues(alpha: 0.53) : Colors.transparent,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(i.icon, size: 19, color: on ? t.gold : t.text),
            const SizedBox(height: 2),
            Text(
              i.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: on ? t.gold : t.muted, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).padding.top;
    // لحد ٥ أدوات بنقسم العرض بالتساوي؛ أكتر من كده بيبقى الشريط بيتزحلق
    // بدل ما الأسماء تتقص.
    final wide = items.length <= 5;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Stack(
        children: [
          IgnorePointer(
            child: Container(
              height: pad + ds.bar + 26,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [t.bgTop, t.bgTop.withValues(alpha: 0)],
                  stops: const [0.55, 1],
                ),
              ),
            ),
          ),
          Positioned(
            top: pad + 8,
            left: 16,
            right: 16,
            child: Container(
              height: ds.bar,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: t.tabBg,
                borderRadius: BorderRadius.circular(ds.radiusPill),
                border: Border.all(color: t.glassBorder),
              ),
              child: wide
                  ? Row(
                      children: [
                        for (final i in items) Expanded(child: _item(i)),
                      ],
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final i in items) SizedBox(width: 64, child: _item(i)),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The floating pill dock: one highlight that glides to the tab you picked.
class Dock extends StatelessWidget {
  final List<({String id, String label, String icon})> items;
  final int index;
  final ValueChanged<int> onTap;
  final AppTheme t;
  final bool badgeOnGuide;
  const Dock({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
    required this.t,
    this.badgeOnGuide = false,
  });

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Positioned(
      left: 0,
      right: 0,
      bottom: (bottom + 4) < 12 ? 12 : bottom + 4,
      child: Center(
        child: Container(
          width: MediaQuery.of(context).size.width * 0.92,
          constraints: const BoxConstraints(maxWidth: 460),
          height: ds.bar,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: t.tabBg,
            borderRadius: BorderRadius.circular(ds.radiusPill),
            border: Border.all(color: t.glassBorder),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 18, offset: const Offset(0, 6)),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, c) {
              final n = items.length;
              final w = c.maxWidth / n;
              return SizedBox(
                width: c.maxWidth,
                height: c.maxHeight,
                child: Stack(
                children: [
                  // The pill sits inside the bar's rounded edge and is exactly one tab wide,
                  // so every tab is the same width and the highlight is never clipped.
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    left: (n - 1 - index) * w + 2,
                    top: 0,
                    bottom: 0,
                    width: w - 4,
                    child: Container(
                      decoration: BoxDecoration(
                        color: t.primary.withValues(alpha: 0.33),
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(color: t.primary.withValues(alpha: 0.53)),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < n; i++)
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onTap(i),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    AppIcon(items[i].icon, size: 20, color: i == index ? t.gold : t.text),
                                    if (badgeOnGuide && items[i].id == 'guide')
                                      Positioned(
                                        top: -2,
                                        right: -4,
                                        child: Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(color: t.gold, shape: BoxShape.circle),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  items[i].label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: i == index ? t.gold : t.muted, fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}


/// حافة الزجاج: خط رفيع لامع من أعلى الشمال بيفضل للشفاف، وحلقة داخلية خفيفة.
class _RimPainter extends CustomPainter {
  final double radius;
  final bool light;
  final double strength;
  _RimPainter({required this.radius, required this.light, required this.strength});

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: (light ? 0.9 : 0.42) * strength),
          Colors.white.withValues(alpha: (light ? 0.35 : 0.10) * strength),
          Colors.white.withValues(alpha: 0.02),
        ],
        stops: const [0, 0.42, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(r.deflate(0.7), stroke);

    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: (light ? 0.55 : 0.07) * strength);
    canvas.drawRRect(r.deflate(2.4), inner);
  }

  @override
  bool shouldRepaint(_RimPainter o) =>
      o.radius != radius || o.light != light || o.strength != strength;
}

class _SheenPainter extends CustomPainter {
  final Color color;
  _SheenPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height < 64 ? size.height : 64.0;
    final rect = Rect.fromLTWH(0, 0, size.width, h);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _SheenPainter old) => old.color != color;
}

/// The big ring counter used by السبحة and الصلاة على النبي: tap to count,
/// long press to reset, a gold arc that fills the round, and a soft flash on a full round.
class RingCounter extends StatefulWidget {
  final AppTheme t;
  final int count;
  final int target;
  final int inRound;
  final double progress;
  final String? sub;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final double size;
  const RingCounter({
    super.key,
    required this.t,
    required this.count,
    required this.progress,
    required this.onTap,
    required this.onLongPress,
    this.target = 0,
    this.inRound = 0,
    this.sub,
    this.size = 258,
  });

  @override
  State<RingCounter> createState() => _RingCounterState();
}

class _RingCounterState extends State<RingCounter> with SingleTickerProviderStateMixin {
  double _scale = 1;
  late final AnimationController _flash =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 640));

  void _down() {
    setState(() => _scale = 0.94);
    Future.delayed(const Duration(milliseconds: 70), () {
      if (mounted) setState(() => _scale = 1);
    });
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final size = widget.size;
    return Center(
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: GestureDetector(
          onTap: () {
            _down();
            widget.onTap();
            if (widget.target > 0 &&
                (widget.count + 1) % widget.target == 0 &&
                !reduceMotion(context)) {
              _flash.forward(from: 0);
            }
          },
          onLongPress: widget.onLongPress,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _RingPainter(t: t, progress: widget.progress, radius: size / 2 - 11)),
                ),
                AnimatedBuilder(
                  animation: _flash,
                  builder: (context, _) {
                    final v = _flash.isAnimating
                        ? ((1 - (_flash.value - 0.2).abs() * 1.6).clamp(0.0, 1.0) * 0.35).toDouble()
                        : 0.0;
                    return IgnorePointer(
                      child: Container(
                        width: size,
                        height: size,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: t.gold.withValues(alpha: v)),
                      ),
                    );
                  },
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      ar('${widget.count}'),
                      style: TextStyle(
                        color: t.text,
                        fontSize: 78,
                        fontWeight: FontWeight.w200,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (widget.sub != null)
                      Text(widget.sub!,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                              color: t.muted, fontSize: 14, fontFeatures: const [FontFeature.tabularFigures()])),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final AppTheme t;
  final double progress;
  final double radius;
  _RingPainter({required this.t, required this.progress, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = t.glassBorder,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..color = t.gold,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.t.id != t.id || old.radius != radius;
}
