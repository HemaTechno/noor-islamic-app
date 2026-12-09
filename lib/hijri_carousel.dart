import 'package:flutter/material.dart';

import 'motion.dart';
import 'package:hijri/hijri_calendar.dart';

import 'hijri_card.dart';
import 'prayer.dart';
import 'theme.dart';
import 'util.dart';

/// How many days are left until ١ رمضان, counting from tomorrow. 0 when today is the first day.
int daysToRamadan(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  for (var i = 0; i <= 400; i++) {
    final d = today.add(Duration(days: i));
    final h = HijriCalendar.fromDate(d);
    if (h.hMonth == 9 && h.hDay == 1) return i;
  }
  return 0;
}

/// How far into the current Hijri year today is: days since 1 Muharram and the year's length.
/// Walked from the calendar itself so a 354 or 355 day year both come out right.
({int day, int len}) hijriYearProgress(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  var back = 0;
  while (back < 400) {
    final h = HijriCalendar.fromDate(today.subtract(Duration(days: back)));
    if (h.hMonth == 1 && h.hDay == 1) break;
    back++;
  }
  final start = today.subtract(Duration(days: back));
  var len = 354;
  for (var i = 300; i <= 400; i++) {
    final h = HijriCalendar.fromDate(start.add(Duration(days: i)));
    if (h.hMonth == 1 && h.hDay == 1) {
      len = i;
      break;
    }
  }
  return (day: back, len: len);
}

/// The first day of the next Ramadan, so the card can name the date it is counting to.
DateTime nextRamadan(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  return today.add(Duration(days: daysToRamadan(now)));
}

/// The Hijri card and, a swipe away, the Ramadan countdown. One card at a time so the screen
/// keeps a single big thing at the top instead of two half cards.
class HijriCarousel extends StatefulWidget {
  final AppTheme t;
  final DateTime? now;
  /// The maghrib the app computed for that day: the Hijri day turns over at it, not at midnight.
  final DateTime? maghrib;
  final int initialPage;
  const HijriCarousel({super.key, required this.t, this.now, this.maghrib, this.initialPage = 0});

  @override
  State<HijriCarousel> createState() => _HijriCarouselState();
}

class _HijriCarouselState extends State<HijriCarousel> {
  late final PageController _p = PageController(initialPage: widget.initialPage);
  late int _page = widget.initialPage;

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now ?? DateTime.now();
    final t = widget.t;
    return Column(
      children: [
        // One fixed slot, tall enough for the longer of the two cards, so a swipe never clips
        // and the screen never jumps.
        SizedBox(
          height: kHijriCardH + 64,
          child: PageView(
            controller: _p,
            onPageChanged: (i) => setState(() => _page = i),
            children: [
              HijriDateCard(t: t, now: now, maghrib: widget.maghrib),
              RamadanCard(t: t, now: now),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 2; i++)
              AnimatedContainer(
                duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: _page == i ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _page == i ? t.gold : t.glassBorder,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// «باقي ٦١ يوم على رمضان» — the same card as the Hijri one: crescent badge, a big number,
/// the gold line under it and the date at the bottom, so the two swipes read as one design.
class RamadanCard extends StatefulWidget {
  final AppTheme t;
  final DateTime? now;
  const RamadanCard({super.key, required this.t, this.now});

  @override
  State<RamadanCard> createState() => _RamadanCardState();
}

class _RamadanCardState extends State<RamadanCard> {
  final _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final now = widget.now;
    final n = now ?? DateTime.now();
    final left = daysToRamadan(n);
    final start = nextRamadan(n);
    final year = HijriCalendar.fromDate(start).hYear;

    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        textScaler: TextScaler.linear(mq.textScaler.scale(1).clamp(0.8, 1.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RepaintBoundary(
            key: _key,
            child: Container(
        constraints: const BoxConstraints(minHeight: kHijriCardH),
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [t.primary.withValues(alpha: 0.22), t.card, t.card],
          ),
          border: Border.all(color: t.glassBorder),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            alignment: AlignmentDirectional.center,
            children: [
              Positioned.fill(
                child: IgnorePointer(child: CustomPaint(painter: HijriRingsPainter(t.gold))),
              ),
              PositionedDirectional(
                top: 6,
                end: 8,
                child: IgnorePointer(
                  child: ColorFiltered(
                    colorFilter: ColorFilter.mode(t.gold, BlendMode.srcIn),
                    child: Opacity(
                      opacity: 0.85,
                      child: Image.asset('assets/logo.png', width: 26, height: 26),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // The moon of 1 Ramadan (a thin waxing hilal), not today's moon: this
                        // card is counting to that night, so its badge shows that night.
                        HijriCrescent(t: t, day: 1, monthLength: 30, size: 42),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('باقي على رمضان',
                                  style: TextStyle(
                                      color: t.muted, fontSize: 12, letterSpacing: 0.4)),
                              const SizedBox(height: 3),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: Text.rich(
                                  TextSpan(children: [
                                    TextSpan(
                                      text: left == 0 ? 'النهارده' : ar('$left'),
                                      style: TextStyle(
                                          color: t.text,
                                          fontSize: left == 0 ? 22 : 26,
                                          fontWeight: FontWeight.w700,
                                          height: 1.12),
                                    ),
                                    TextSpan(
                                      text: left == 0 ? ' رمضان' : ' يوم',
                                      style: TextStyle(
                                          color: t.text,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          height: 1.12),
                                    ),
                                  ]),
                                  maxLines: 1,
                                  softWrap: false,
                                  textDirection: TextDirection.rtl,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text('١ رمضان ${ar('$year')} هـ',
                                  style: TextStyle(color: t.gold, fontSize: 13.5)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Container(height: 1, color: t.glassBorder),
                    const SizedBox(height: 4),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text('${gregText(start)} ${ar('${start.year}')}',
                          maxLines: 1,
                          softWrap: false,
                          style: hijriGregStyle(t)),
                    ),
                    // The card's lower half is otherwise empty: a quiet line showing how much of
                    // the way to Ramadan has already gone, so the space carries a fact.
                    const SizedBox(height: 2),
                    LayoutBuilder(
                      builder: (c, box) {
                        final p = hijriYearProgress(n);
                        final frac = (p.day / p.len).clamp(0.03, 1.0);
                        // The bar with its count under it, the way the Hijri card carries its
                        // moon strip: same dim grey, same small size.
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            LayoutBuilder(builder: (c, bar) {
                          return Stack(
                            alignment: AlignmentDirectional.centerStart,
                            children: [
                              Container(
                                height: 3,
                                decoration: BoxDecoration(
                                  color: t.glassBorder,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              Container(
                                height: 3,
                                width: bar.maxWidth * frac,
                                decoration: BoxDecoration(
                                  color: t.gold.withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              Positioned(
                                left: (bar.maxWidth * (1 - frac) - 4)
                                    .clamp(0.0, bar.maxWidth - 8),
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                      shape: BoxShape.circle, color: t.gold),
                                ),
                              ),
                            ],
                          );
                            }),
                            const SizedBox(height: 3),
                            // «مضى ١٧٦ يوم» — the bar's own number, under it.
                            Text('مضى ${ar('${p.day}')} يوم',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: t.muted, fontSize: 10.5)),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
            ),
          const SizedBox(height: 8),
          CardShareButton(
            t: t,
            boundaryKey: _key,
            filePrefix: 'baseera-ramadan',
            text: 'باقي على رمضان · من تطبيق بصيرة',
          ),
        ],
      ),
    );
  }
}
