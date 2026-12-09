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
import './clock.dart';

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
      final file = File('${dir.path}/baseera-hijri-${clockNow().millisecondsSinceEpoch}.png');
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
    final now = widget.now ?? clockNow();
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

    // A card that scales with a huge system font would clip its own text, so the card
    // clamps the scale and lets FittedBox do the rest.
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        textScaler: TextScaler.linear(mq.textScaler.scale(1).clamp(0.8, 1.2)),
      ),
      child: Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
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
          // Width is pinned to the card's content box: a Stack lays a non-positioned child
          // out with loose constraints, which let the column shrink and sit flush right,
          // pushing the date past the card's padding and clipping it.
          SizedBox(
            width: double.infinity,
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _Crescent(t: t),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('التاريخ الهجري',
                            style: TextStyle(color: t.muted, fontSize: 12, letterSpacing: 0.4)),
                        const SizedBox(height: 3),
                        // Scales down instead of ellipsizing: a long month name never loses letters.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text('$day $month',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                  color: t.text, fontSize: 30, fontWeight: FontWeight.w700, height: 1.15)),
                        ),
                        const SizedBox(height: 2),
                        Text(year, style: TextStyle(color: t.gold, fontSize: 14.5)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  // The mark balances the crescent on the other side of the card, small enough
                  // that the date stays the loudest thing on it.
                  Opacity(
                    opacity: 0.85,
                    // The arch from the mark itself, without the wordmark: at this size the
                    // word is a smudge, the arch still reads.
                    child: Image.asset('assets/logo_mark.png', width: 44),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Container(height: 1, color: t.glassBorder),
              const SizedBox(height: 9),
              // The Gregorian line shrinks to fit rather than running past the card's edge.
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(greg,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(color: t.text, fontSize: 14.5, letterSpacing: 0.2)),
                ),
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

/// The crescent in a soft glow, drawn rather than bundled so it stays crisp when shared.
class _Crescent extends StatelessWidget {
  final AppTheme t;
  const _Crescent({required this.t});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [
          t.gold.withValues(alpha: 0.22),
          t.gold.withValues(alpha: 0.04),
        ]),
      ),
      child: Center(
        child: SizedBox(
          width: 30,
          height: 30,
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
