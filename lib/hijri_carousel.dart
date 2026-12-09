import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';

import 'icons.dart';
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
  final int initialPage;
  const HijriCarousel({super.key, required this.t, this.now, this.initialPage = 0});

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
          height: 214,
          child: PageView(
            controller: _p,
            onPageChanged: (i) => setState(() => _page = i),
            children: [
              HijriDateCard(t: t, now: now),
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
                duration: const Duration(milliseconds: 200),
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

/// «باقي ٨٣ يوم على رمضان» — the one number people actually want from a Hijri calendar.
class RamadanCard extends StatelessWidget {
  final AppTheme t;
  final DateTime? now;
  const RamadanCard({super.key, required this.t, this.now});

  @override
  Widget build(BuildContext context) {
    final n = now ?? DateTime.now();
    final left = daysToRamadan(n);
    final start = nextRamadan(n);
    final year = HijriCalendar.fromDate(start).hYear;
    final days = left == 0 ? 'النهارده' : '${ar('$left')}';
    return Container(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIcon('moon', size: 17, color: t.gold),
              const SizedBox(width: 8),
              Text('باقي على رمضان',
                  style: TextStyle(color: t.muted, fontSize: 12, letterSpacing: 0.4)),
              const Spacer(),
              Text('١ رمضان ${ar('$year')} هـ',
                  style: TextStyle(color: t.gold, fontSize: 12.5)),
            ],
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // A number in an Arabic paragraph: LTR so bidi never flips the digits.
              Text(days,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      color: t.text, fontSize: 52, fontWeight: FontWeight.w700, height: 1)),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Text(left == 0 ? 'النهارده رمضان' : 'يوم',
                    style: TextStyle(color: t.text, fontSize: 16)),
              ),
            ],
          ),
          const Spacer(),
          Container(height: 1, color: t.glassBorder),
          const SizedBox(height: 8),
          Text(gregText(start), style: TextStyle(color: t.muted, fontSize: 13)),
        ],
      ),
    );
  }
}
