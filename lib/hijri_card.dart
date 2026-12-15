import 'dart:io';
import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'card_share.dart';
import 'icons.dart';
import 'prayer.dart';
import 'theme.dart';
import 'util.dart';
import './clock.dart';

/// The Gregorian line under both cards. Bold and a size up from the old 15.5: at the lighter
/// weight the ٩ in «٩ ديسمبر» reads as a small raised blob on a phone screen, and the bold
/// numeral sits solid like the ٢٩ in the title. `height` is left loose on purpose — a tight line
/// box clips the top of the ٩.
TextStyle hijriGregStyle(AppTheme t) => TextStyle(
      color: t.text,
      fontSize: 15.5,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
      height: 1.4,
    );

/// Both carousel cards are laid out at this height so a swipe never changes the card's size.
/// Sized to his own crop of the card, roughly 2.3:1: shorter and wider than the first cut.
const double kHijriCardH = 150;

/// «شارك الكارت» — snapshots the card it points at and hands it to the share sheet.
class CardShareButton extends StatefulWidget {
  final AppTheme t;
  final GlobalKey boundaryKey;
  final String filePrefix;
  final String text;
  const CardShareButton({
    super.key,
    required this.t,
    required this.boundaryKey,
    required this.filePrefix,
    required this.text,
  });

  @override
  State<CardShareButton> createState() => _CardShareButtonState();
}

class _CardShareButtonState extends State<CardShareButton> {
  bool _busy = false;

  /// حفظ مباشر في معرض الصور، من غير شيت مشاركة.
  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await captureCard(widget.boundaryKey, widget.t.card);
      if (bytes == null) return;
      final ok = await saveImageToGallery(
        bytes,
        '${widget.filePrefix}-${clockNow().millisecondsSinceEpoch}',
      );
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(ok ? 'اتحفظت في معرض الصور' : 'مقدرتش أحفظ الصورة'),
        ),
      );
    } catch (_) {
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // من نفس مسار الحفظ: الصورة اللي بتتشارك بتحمل شريط @basira.media زي اللي بتتحفظ.
      final png = await captureCard(widget.boundaryKey, widget.t.card);
      if (png == null) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${widget.filePrefix}-${clockNow().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(png);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path)],
        text: widget.text,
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
    Widget pill(String icon, String label, VoidCallback onTap) => GestureDetector(
          onTap: _busy ? null : onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: t.glass,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: t.glassBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(icon, size: 16, color: t.gold),
                const SizedBox(width: 8),
                Text(_busy ? '…' : label, style: TextStyle(color: t.text, fontSize: 13.5)),
              ],
            ),
          ),
        );
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          pill('download', 'حفظ الصورة', _save),
          const SizedBox(width: 8),
          pill('share', 'شارك', _share),
        ],
      ),
    );
  }
}

/// كارت التاريخ الهجري — the hijri day and month big, the hijri year under it, then the Gregorian
/// date, with a crescent in a soft glow. The card itself is what gets shared as an image.
class HijriDateCard extends StatefulWidget {
  final AppTheme t;
  final DateTime? now;
  /// The maghrib the app computed: the Hijri day turns over at it, not at midnight.
  final DateTime? maghrib;
  const HijriDateCard({super.key, required this.t, this.now, this.maghrib});

  @override
  State<HijriDateCard> createState() => _HijriDateCardState();
}

class _HijriDateCardState extends State<HijriDateCard> {
  final _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final now = widget.now ?? clockNow();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
            key: _key, child: _HijriCardBody(t: t, now: now, maghrib: widget.maghrib)),
        const SizedBox(height: 8),
        CardShareButton(
          t: t,
          boundaryKey: _key,
          filePrefix: 'baseera-hijri',
          text: 'التاريخ الهجري من تطبيق بصيرة',
        ),
      ],
    );
  }
}

class _HijriCardBody extends StatelessWidget {
  final AppTheme t;
  final DateTime now;
  final DateTime? maghrib;
  const _HijriCardBody({required this.t, required this.now, this.maghrib});

  @override
  Widget build(BuildContext context) {
    var day = '';
    var month = '';
    var year = '';
    var hDay = 15;
    var hLen = 30;
    try {
      HijriCalendar.language = 'ar';
      final h = HijriCalendar.fromDate(hijriDayAt(now, maghrib));
      day = ar('${h.hDay}');
      hDay = h.hDay;
      // 30 unless tomorrow falls in the next month.
      hLen = HijriCalendar.fromDate(
                  hijriDayAt(now, maghrib).add(const Duration(days: 1)))
              .hMonth ==
          h.hMonth
      ? 30
      : 29;
      month = h.getLongMonthName();
      year = '${ar('${h.hYear}')} هـ';
    } catch (_) {}
    const months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
    ];

    const weekdays = [
      'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
    ];
    final greg =
        '${weekdays[now.weekday - 1]} ${ar('${now.day}')} ${months[now.month - 1]} ${ar('${now.year}')}';

    // A card that scales with a huge system font would clip its own text, so the card
    // clamps the scale and lets FittedBox do the rest.
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        textScaler: TextScaler.linear(mq.textScaler.scale(1).clamp(0.8, 1.2)),
      ),
      child: Container(
      constraints: const BoxConstraints(minHeight: kHijriCardH),
      padding: const EdgeInsets.fromLTRB(18, 11, 18, 11),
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
        alignment: AlignmentDirectional.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: HijriRingsPainter(t.gold))),
          ),
          // The app's own logo file, small and quiet, in the corner of the card.
          PositionedDirectional(
            top: 6,
            end: 8,
            child: IgnorePointer(
              // The real logo, in its own colours. Tinting it to one colour turned بصيرة into
              // what looked like a generic mosque icon, so it is drawn as it is.
              child: Image.asset('assets/logo.png', width: 30, height: 30),
            ),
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
                  HijriCrescent(t: t, day: hDay, monthLength: hLen, size: 42),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('التاريخ الهجري',
                            style: TextStyle(color: t.muted, fontSize: 11, letterSpacing: 0.4)),
                        const SizedBox(height: 3),
                        // Scales down instead of ellipsizing: a long month name never loses letters.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text('$day $month',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                  color: t.text, fontSize: 27, fontWeight: FontWeight.w700, height: 1.12)),
                        ),
                        const SizedBox(height: 2),
                        Text(year, style: TextStyle(color: t.gold, fontSize: 13.5)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Container(height: 1, color: t.glassBorder),
              const SizedBox(height: 7),
              // The Gregorian line shrinks to fit rather than running past the card's edge.
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(greg,
                    maxLines: 1, softWrap: false, style: hijriGregStyle(t)),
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

/// How much of the moon is lit, 0 = new, 1 = full, for a day of a lunar month.
/// Clamped at the low end so the first day still draws a hairline instead of nothing.
double moonFraction(int day, int monthLength) {
  final len = monthLength <= 0 ? 30 : monthLength;
  final t = ((day - 1) / len).clamp(0.0, 1.0);
  return ((1 - math.cos(2 * math.pi * t)) / 2).clamp(0.07, 1.0);
}

/// True while the moon is growing (first half of the month), false while it is shrinking.
bool moonWaxing(int day, int monthLength) => day <= (monthLength / 2).ceil();

/// The moon of the day, drawn from the phase rather than bundled as an image: it grows through
/// the first half of the month and shrinks through the second, the way it looks in the sky.
class HijriCrescent extends StatelessWidget {
  final AppTheme t;
  final int day;
  final int monthLength;
  final double size;
  const HijriCrescent(
      {required this.t, this.day = 15, this.monthLength = 30, this.size = 58, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [
          t.gold.withValues(alpha: 0.22),
          t.gold.withValues(alpha: 0.04),
        ]),
      ),
      child: Center(
        child: SizedBox(
          width: size * 0.52,
          height: size * 0.52,
          child: CustomPaint(
            painter: _MoonPainter(t.gold, moonFraction(day, monthLength),
                moonWaxing(day, monthLength)),
          ),
        ),
      ),
    );
  }
}

/// The month's moons in one quiet row: one per day, today in gold, the rest dim, every one
/// drawn by the same phase function as the big badge.
class HijriMoonStrip extends StatelessWidget {
  final AppTheme t;
  final int day;
  final int monthLength;
  final double size;
  const HijriMoonStrip({
    required this.t,
    required this.day,
    required this.monthLength,
    this.size = 7,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final len = monthLength <= 0 ? 30 : monthLength;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var d = 1; d <= len; d++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 0.6),
            child: SizedBox(
              width: size,
              height: size,
              child: CustomPaint(
                painter: _MoonPainter(
                  d == day ? t.gold : t.gold.withValues(alpha: 0.34),
                  moonFraction(d, len),
                  moonWaxing(d, len),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MoonPainter extends CustomPainter {
  final Color color;
  final double fraction;
  final bool waxing;
  _MoonPainter(this.color, this.fraction, this.waxing);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final r = s * 0.44;
    final rect = Rect.fromCircle(center: c, radius: r);
    // The lit limb, as a half disk: the right half, mirrored afterwards when the moon wanes.
    final half = Path()
      ..addArc(rect, -math.pi / 2, math.pi)
      ..close();
    // The terminator: half of an ellipse whose width is what is left of the disk once the dark
    // side has taken its share. A thin crescent has a wide terminator, a full moon a flat one.
    final a = r * (1 - 2 * fraction).abs();
    final ell = Rect.fromCenter(center: c, width: 2 * a, height: 2 * r);
    final lit = fraction <= 0.5
        // Crescent: cut the dark ellipse out of the lit half.
        ? Path.combine(
            PathOperation.difference,
            half,
            Path()..addArc(ell, -math.pi / 2, math.pi)..close())
        // Gibbous: add the far half of the ellipse, so the dark side is the thin sliver.
        : Path.combine(
            PathOperation.union,
            half,
            Path()..addArc(ell, math.pi / 2, math.pi)..close());

    final paint = Paint()..color = color;
    if (waxing) {
      canvas.drawPath(lit, paint);
    } else {
      // Mirror left to right: a waning moon is lit on the other side.
      canvas.save();
      canvas.translate(c.dx, 0);
      canvas.scale(-1, 1);
      canvas.translate(-c.dx, 0);
      canvas.drawPath(lit, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MoonPainter old) =>
      old.color != color || old.fraction != fraction || old.waxing != waxing;
}

/// The faint concentric rings in the corners of the card.
class HijriRingsPainter extends CustomPainter {
  final Color color;

  /// The bottom-left rings are skipped where something else already lives in that corner.
  final bool bottomLeft;
  HijriRingsPainter(this.color, {this.bottomLeft = true});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color.withValues(alpha: 0.10);
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(Offset(size.width + 8, -6), 26.0 * i, p);
      if (bottomLeft) canvas.drawCircle(Offset(-10, size.height + 6), 22.0 * i, p);
    }
  }

  @override
  bool shouldRepaint(HijriRingsPainter old) =>
      old.color != color || old.bottomLeft != bottomLeft;
}
