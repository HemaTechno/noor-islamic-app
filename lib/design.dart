import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// نظام بصيرة: الرموز اللي كل الشاشات بتشتغل بيها. أي مسافة أو زاوية أو مدة حركة
/// في التطبيق بتيجي من هنا، عشان كل حاجة تبقى من نفس العيلة.
class Bs {
  // الزوايا
  static const double rCard = 22;
  static const double rSheet = 26;
  static const double rPill = 999;

  // المسافات
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s24 = 24;

  // الحركة: خروج ناعم، مفيش ارتداد
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 320);
  static const Curve ease = Curves.easeOutCubic;

  // مقاسات الأيقونات
  static const double iconSm = 18;
  static const double icon = 22;
  static const double iconLg = 26;
}

/// الفاصل المميز: موجة زمردي فوقها موجة ذهبي — نفس العلامة اللي في الإعلان،
/// بقت فاصل الأقسام في التطبيق كله.
class WaveDivider extends StatelessWidget {
  final double height;
  final double opacity;
  const WaveDivider({super.key, this.height = 14, this.opacity = 1});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _WavePainter(opacity)),
    );
  }
}

class _WavePainter extends CustomPainter {
  final double opacity;
  _WavePainter(this.opacity);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Path wave(double yOff) {
      final p = Path()..moveTo(0, yOff);
      const steps = 48;
      for (var i = 0; i <= steps; i++) {
        final x = w * i / steps;
        final y = yOff + math.sin((i / steps) * math.pi * 2) * (h * 0.16);
        p.lineTo(x, y);
      }
      return p;
    }

    final green = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF3FA98C).withValues(alpha: 0.9 * opacity);
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFD9B36A).withValues(alpha: 0.75 * opacity);
    canvas.drawPath(wave(h * 0.34), green);
    canvas.drawPath(wave(h * 0.62), gold);
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) => old.opacity != opacity;
}

/// عنوان قسم: كلمة بخط العرض + خط ذهبي رفيع تحتها. بدل العناوين المتفاوتة.
class SectionHead extends StatelessWidget {
  final String title;
  final AppTheme t;
  final String? trailing;
  final Widget? action;
  const SectionHead({
    super.key,
    required this.title,
    required this.t,
    this.trailing,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Bs.s12, top: Bs.s4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  height: 1.4,
                  width: 46,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [t.gold, t.gold.withValues(alpha: 0)]),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null)
            Text(trailing!, style: TextStyle(color: t.muted, fontSize: 12)),
          if (action != null) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}
