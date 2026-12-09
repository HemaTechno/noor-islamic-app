import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'icons.dart';
import 'theme.dart';
import 'util.dart';

/// كارت التاريخ الهجري — the hijri day and month big, the hijri year under it, then the Gregorian
/// date, with a crescent in a soft glow. The card itself is what gets shared as an image.
class HijriDateCard extends StatefulWidget {
  final AppTheme t;
  final DateTime? now;
  const HijriDateCard({super.key, required this.t, this.now});

  @override
  State<HijriDateCard> createState() => _HijriDateCardState();
}

class _HijriDateCardState extends State<HijriDateCard> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final boundary = _key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/baseera-hijri-${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes.buffer.asUint8List());
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path)],
        text: 'التاريخ الهجري من تطبيق بصيرة',
      ));
    } catch (_) {
      // A cancelled or unavailable share sheet is not an error worth showing.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final now = widget.now ?? DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(key: _key, child: _HijriCardBody(t: t, now: now)),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: GestureDetector(
            onTap: _share,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: t.glass,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.glassBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon('share', size: 14, color: t.gold),
                  const SizedBox(width: 6),
                  Text(_busy ? 'بجهّز الصورة…' : 'شارك الكارت',
                      style: TextStyle(color: t.text, fontSize: 12.5)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HijriCardBody extends StatelessWidget {
  final AppTheme t;
  final DateTime now;
  const _HijriCardBody({required this.t, required this.now});

  @override
  Widget build(BuildContext context) {
    var day = '';
    var month = '';
    var year = '';
    try {
      HijriCalendar.language = 'ar';
      final h = HijriCalendar.fromDate(now);
      day = ar('${h.hDay}');
      month = h.getLongMonthName();
      year = '${ar('${h.hYear}')} هـ';
    } catch (_) {}
    const months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
    ];
    final greg = '${ar('${now.day}')} ${months[now.month - 1]} ${ar('${now.year}')}';

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [t.primary.withValues(alpha: 0.22), t.card, t.card],
        ),
        border: Border.all(color: t.glassBorder),
      ),
      // Clipped so the corner texture stays inside the card instead of spilling onto the screen.
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _RingsPainter(t.gold))),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _Crescent(t: t),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('التاريخ الهجري',
                            style: TextStyle(color: t.muted, fontSize: 12, letterSpacing: 0.4)),
                        const SizedBox(height: 6),
                        Text('$day $month',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: t.text, fontSize: 30, fontWeight: FontWeight.w700, height: 1.15)),
                        const SizedBox(height: 4),
                        Text(year, style: TextStyle(color: t.gold, fontSize: 14.5)),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Container(height: 1, color: t.glassBorder),
              ),
              Row(
                children: [
                  Text('ميلادي', style: TextStyle(color: t.muted, fontSize: 11.5)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(greg,
                        textAlign: TextAlign.right,
                        style: TextStyle(color: t.text, fontSize: 14.5)),
                  ),
                ],
              ),
            ],
          ),
        ],
        ),
      ),
    );
  }
}

/// The crescent in a soft glow, drawn rather than bundled so it stays crisp when shared.
class _Crescent extends StatelessWidget {
  final AppTheme t;
  const _Crescent({required this.t});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 66,
      height: 66,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [
          t.gold.withValues(alpha: 0.22),
          t.gold.withValues(alpha: 0.04),
        ]),
      ),
      child: Center(
        child: SizedBox(
          width: 34,
          height: 34,
          child: CustomPaint(painter: _CrescentPainter(t.gold)),
        ),
      ),
    );
  }
}

class _CrescentPainter extends CustomPainter {
  final Color color;
  _CrescentPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final path = Path()..addOval(Rect.fromCircle(center: Offset(s * 0.46, s * 0.5), radius: s * 0.42));
    final cut = Path()..addOval(Rect.fromCircle(center: Offset(s * 0.66, s * 0.36), radius: s * 0.38));
    canvas.drawPath(Path.combine(PathOperation.difference, path, cut), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CrescentPainter old) => old.color != color;
}

/// The faint concentric rings in the corners of the card.
class _RingsPainter extends CustomPainter {
  final Color color;
  _RingsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color.withValues(alpha: 0.10);
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(Offset(size.width + 8, -6), 26.0 * i, p);
      canvas.drawCircle(Offset(-10, size.height + 6), 22.0 * i, p);
    }
    canvas.drawArc(Rect.fromCircle(center: Offset(size.width * 0.5, size.height * 0.5),
        radius: math.min(size.width, size.height) * 0.9), 0, 0.0001, false, p);
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.color != color;
}
