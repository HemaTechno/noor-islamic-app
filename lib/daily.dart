import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'asset_io.dart';
import 'icons.dart';
import 'prayer.dart' show StreakStats, fardKeys;
import 'theme.dart';
import 'util.dart';
import 'widgets.dart';
import './clock.dart';
import 'card_share.dart';

/// حديث اليوم وآية اليوم وسلسلة الصلوات — the three cards main puts under the home shape.

// ── حديث اليوم ───────────────────────────────────────────────────────────────
class _Hadith {
  final String t; // المتن
  final String b; // الكتاب
  final String r; // الراوي
  final int n; // الرقم
  const _Hadith(this.t, this.b, this.r, this.n);
}

const _books = {'bukhari': 'البخاري', 'muslim': 'مسلم'};

Future<List<_Hadith>>? _hadithFuture;
Future<List<_Hadith>> _loadHadith() => _hadithFuture ??= assetLoader('assets/hadith/daily-hadith.json').then((raw) {
      final list = jsonDecode(raw);
      if (list is! List) return <_Hadith>[];
      return [
        for (final j in list)
          if (j is Map)
            _Hadith('${j['t'] ?? ''}', '${j['b'] ?? ''}', '${j['r'] ?? ''}', (j['n'] as num?)?.toInt() ?? 0),
      ];
    }).catchError((_) => <_Hadith>[]);

class DailyHadithCard extends StatefulWidget {
  final AppTheme t;
  const DailyHadithCard({super.key, required this.t});

  @override
  State<DailyHadithCard> createState() => _DailyHadithCardState();
}

class _DailyHadithCardState extends State<DailyHadithCard> {
  final _cardKey = GlobalKey();

  void _say(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return FutureBuilder<List<_Hadith>>(
      future: _loadHadith(),
      builder: (ctx, snap) {
        final list = snap.data;
        if (list == null || list.isEmpty) return const SizedBox.shrink();
        // The same hadith for the whole day, for everyone, then the next one tomorrow.
        final days = clockNow().millisecondsSinceEpoch ~/ 86400000;
        final h = list[days % list.length];
        final src = 'رواه ${_books[h.b] ?? h.b}'
            '${h.n > 0 ? ' · ${ar('${h.n}')}' : ''}'
            '${h.r.isNotEmpty ? ' · عن ${h.r}' : ''}';
        final body = '${h.t}\n\n$src\n— بصيرة';
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: RepaintBoundary(
            key: _cardKey,
            child: Glass(
            t: t,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AppIcon('sparkles', size: 16, color: t.gold),
                    const SizedBox(width: 6),
                    Text('حديث اليوم',
                        style: TextStyle(color: t.gold, fontSize: 14, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showCardShareSheet(
                        context,
                        t: t,
                        cardKey: _cardKey,
                        text: body,
                        name: 'baseera-hadith',
                        note: 'حديث اليوم — بصيرة',
                        say: _say,
                      ),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: t.glass,
                              shape: BoxShape.circle,
                              border: Border.all(color: t.glassBorder),
                            ),
                            child: Center(child: AppIcon('share', size: 15, color: t.gold)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(salawat(h.t), textAlign: TextAlign.right, style: TextStyle(color: t.text, fontSize: 17, height: 32 / 17)),
                const SizedBox(height: 10),
                Text(src, textAlign: TextAlign.right, style: TextStyle(color: t.muted, fontSize: 11)),
              ],
            ),
          ),
          ),
        );
      },
    );
  }
}

// ── آية اليوم ────────────────────────────────────────────────────────────────
class _Ayah {
  final String text, ref, meaning;
  const _Ayah(this.text, this.ref, this.meaning);
}

Future<List<_Ayah>>? _ayahFuture;
Future<List<_Ayah>> _loadAyahs() => _ayahFuture ??= assetLoader('assets/ayahs.json').then((raw) {
      final list = jsonDecode(raw);
      if (list is! List) return <_Ayah>[];
      return [
        for (final j in list)
          if (j is Map) _Ayah('${j['text'] ?? ''}', '${j['ref'] ?? ''}', '${j['meaning'] ?? ''}'),
      ];
    }).catchError((_) => <_Ayah>[]);

class AyahOfDayCard extends StatefulWidget {
  final AppTheme t;
  const AyahOfDayCard({super.key, required this.t});

  @override
  State<AyahOfDayCard> createState() => _AyahOfDayCardState();
}

class _AyahOfDayCardState extends State<AyahOfDayCard> {
  bool _liked = false;
  final _cardKey = GlobalKey();

  void _say(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return FutureBuilder<List<_Ayah>>(
      future: _loadAyahs(),
      builder: (ctx, snap) {
        final list = snap.data;
        if (list == null || list.isEmpty) return const SizedBox.shrink();
        final days = clockNow().millisecondsSinceEpoch ~/ 86400000;
        final a = list[days % list.length];
        final body = '${a.text}\n\n${a.ref}\n${a.meaning}\n— بصيرة';
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: RepaintBoundary(
            key: _cardKey,
            child: Glass(
            t: t,
            strong: true,
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: t.glass,
                        shape: BoxShape.circle,
                        border: Border.all(color: t.glassBorder),
                      ),
                      child: Center(child: AppIcon('moon', size: 20, color: t.gold)),
                    ),
                    Container(width: 1, height: 40, color: t.glassBorder),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('بصيرة',
                              style: TextStyle(color: t.text, fontSize: 13, fontWeight: FontWeight.w700)),
                          const SizedBox(width: 4),
                          AppIcon('checkCircle', size: 14, color: t.primary),
                          const SizedBox(width: 4),
                          Text('· آية اليوم', style: TextStyle(color: t.muted, fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(a.text,
                          textAlign: TextAlign.right,
                          style: TextStyle(color: t.text, fontSize: 19, height: 2.0, fontFamily: 'AmiriQuran')),
                      const SizedBox(height: 6),
                      Text(a.ref, textAlign: TextAlign.right, style: TextStyle(color: t.gold, fontSize: 12)),
                      const SizedBox(height: 8),
                      Text(a.meaning,
                          textAlign: TextAlign.right,
                          style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.8)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => setState(() => _liked = !_liked),
                            child: Row(
                              children: [
                                AppIcon('heart', size: 21, color: _liked ? const Color(0xFFF0506E) : t.muted),
                                // No counter: the heart is a private mark, not a tally we do not have.
                              ],
                            ),
                          ),
                          const SizedBox(width: 18),
                          GestureDetector(
                            onTap: () => showCardShareSheet(
                              context,
                              t: t,
                              cardKey: _cardKey,
                              text: body,
                              name: 'baseera-ayah',
                              note: 'آية اليوم — بصيرة',
                              say: _say,
                            ),
                            child: Row(
                              children: [
                                AppIcon('arrowUpRight', size: 21, color: t.muted),
                                const SizedBox(width: 4),
                                Text('مشاركة', style: TextStyle(color: t.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ),
        );
      },
    );
  }
}

// ── سلسلة الصلوات ────────────────────────────────────────────────────────────
const _narrowDay = {1: 'ن', 2: 'ث', 3: 'ر', 4: 'خ', 5: 'ج', 6: 'س', 7: 'ح'};

class PrayerStreakCard extends StatelessWidget {
  final AppTheme t;
  final StreakStats stats;
  const PrayerStreakCard({super.key, required this.t, required this.stats});

  @override
  Widget build(BuildContext context) {
    const milestones = [3, 7, 14, 30, 60, 100, 365];
    final got = milestones.where((m) => stats.best >= m).fold<int>(0, (a, b) => b > a ? b : a);
    final nxt = milestones.where((m) => m > stats.cur).fold<int?>(null, (a, b) => a == null || b < a ? b : a);
    final lit = stats.cur > 0;
    Widget box(Widget icon, String value, Color color, String label) => Expanded(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  icon,
                  const SizedBox(width: 6),
                  Text(value, style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(color: t.muted, fontSize: 11.5)),
            ],
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Glass(
        t: t,
        strong: true,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppIcon('flame', size: 22, color: lit ? const Color(0xFFFFB02E) : t.muted),
                const SizedBox(width: 6),
                Text('سلسلة الصلوات',
                    style: TextStyle(color: t.text, fontSize: 15, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                box(
                  AppIcon('flame', size: 26, color: lit ? const Color(0xFFFFB02E) : t.muted),
                  ar('${stats.cur}'),
                  lit ? const Color(0xFFFFB02E) : t.muted,
                  'يوم متتالي',
                ),
                Container(width: 1, height: 34, color: t.glassBorder),
                box(AppIcon('star', size: 20, color: t.text), ar('${stats.best}'), t.text, 'أفضل سلسلة'),
                Container(width: 1, height: 34, color: t.glassBorder),
                box(
                  AppIcon('checkCircle', size: 20, color: t.text),
                  '${ar('${stats.doneToday}')}/${ar('${fardKeys.length}')}',
                  t.text,
                  'صلوات اليوم',
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: t.gold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.gold.withValues(alpha: got > 0 ? 0.5 : 0.2)),
                  ),
                  child: Row(
                    children: [
                      AppIcon('sparkles', size: 14, color: t.gold),
                      const SizedBox(width: 5),
                      Text(got > 0 ? 'وسام ${ar('$got')} يوم' : 'لسه مفيش وسام',
                          style: TextStyle(color: t.gold, fontSize: 11.5)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (nxt != null)
                  Expanded(
                    child: Text(
                      'باقي ${ar('${nxt - stats.cur}')} يوم على وسام ${ar('$nxt')}',
                      textAlign: TextAlign.right,
                      style: TextStyle(color: t.muted, fontSize: 11),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final d in stats.week)
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          height: 30,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: d.full ? t.primary : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: d.full
                                  ? t.primary
                                  : d.count > 0
                                      ? t.gold
                                      : t.glassBorder,
                              width: d.today ? 2 : 1,
                            ),
                          ),
                          child: Center(
                            child: d.full
                                ? const AppIcon('check', size: 12, color: Colors.white)
                                : Text(
                                    d.count > 0 ? ar('${d.count}') : '',
                                    style: TextStyle(color: t.muted, fontSize: 10),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          d.label,
                          style: TextStyle(color: d.today ? t.text : t.muted, fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              stats.cur > 0
                  ? 'كمّل ${ar('${fardKeys.length - stats.doneToday}')} كمان النهاردة عشان السلسلة تكمل'
                  : 'علّم على الصلوات الخمس بعد ما تصلّيها عشان تبدأ سلسلتك',
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
