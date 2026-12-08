import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../icons.dart';
import '../motion.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class WirdScreen extends StatefulWidget {
  final AppTheme t;
  final VoidCallback onChanged;
  const WirdScreen({super.key, required this.t, required this.onChanged});

  @override
  State<WirdScreen> createState() => _WirdScreenState();
}

class _WirdScreenState extends State<WirdScreen> {
  Future<void> _add(int n) async {
    final today = dayKey();
    final cur = Store.wird.days[today] ?? 0;
    setState(() => Store.wird.days[today] = (cur + n).clamp(0, 604));
    await Store.saveWird();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final today = dayKey();
    final read = Store.wird.days[today] ?? 0;
    final target = Store.wird.target;
    final done = read >= target && read > 0;
    final streak = Store.streak();
    final progress = target <= 0 ? 0.0 : (read / target).clamp(0.0, 1.0);
    final total = Store.wird.days.values.fold<int>(0, (a, b) => a + b);
    final bestDay = Store.wird.days.values.isEmpty ? 0 : Store.wird.days.values.reduce((a, b) => a > b ? a : b);
    final best = _bestStreak();

    return ListView(
      padding: const EdgeInsets.fromLTRB(ds.pad, 6, ds.pad, ds.pad),
      children: [
        Row(
          children: [
            Text('الورد اليومي',
                style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w800, height: 1.3)),
            const Spacer(),
            if (streak > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFB02E).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    AppIcon('flame', size: 14, color: const Color(0xFFFFB02E)),
                    const SizedBox(width: 5),
                    Text(ar('$streak'),
                        style: const TextStyle(
                            color: Color(0xFFFFB02E), fontSize: 12, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 3),
        Text('ورد ثابت كل يوم، بيتحسب لوحده من غير نت.',
            style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6)),
        const SizedBox(height: 14),
        Glass(
          t: t,
          strong: true,
          radius: 26,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  RollingNumber(
                    ar('$read'),
                    style: TextStyle(
                      color: done ? t.primary : t.text,
                      fontSize: 52,
                      height: 0.95,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6, right: 6),
                    child: Text('من ${ar('$target')} صفحات',
                        style: TextStyle(color: t.muted, fontSize: 12.5)),
                  ),
                  const Spacer(),
                  Pressable(
                    onTap: () => _add(-1),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: t.text.withValues(alpha: 0.14)),
                      ),
                      child: Center(child: AppIcon('minus', size: 17, color: t.muted)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Pressable(
                    key: const ValueKey('wird-plus'),
                    onTap: () => _add(1),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: t.primary),
                      child: Center(child: AppIcon('plus', size: 17, color: Colors.white, stroke: 2.2)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TideBar(progress: progress, color: done ? t.primary : t.gold, trackColor: t.text.withValues(alpha: 0.07), height: 5),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    done ? 'تم ورد النهارده، تقبّل الله' : 'فاضل ${ar('${(target - read).clamp(0, 99)}')} صفحات',
                    style: TextStyle(color: done ? t.primary : t.muted, fontSize: 11.5, fontWeight: done ? FontWeight.w700 : FontWeight.w500),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: t.text.withValues(alpha: 0.10)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Pressable(
                          onTap: () {
                            if (Store.wird.target <= 1) return;
                            setState(() => Store.wird.target -= 1);
                            Store.saveWird();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: AppIcon('minus', size: 12, color: t.muted),
                          ),
                        ),
                        Text('الهدف ${ar('$target')}',
                            style: TextStyle(color: t.muted, fontSize: 11)),
                        Pressable(
                          onTap: () {
                            if (Store.wird.target >= 20) return;
                            setState(() => Store.wird.target += 1);
                            Store.saveWird();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: AppIcon('plus', size: 12, color: t.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Glass(
          t: t,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('آخر أسبوع', style: TextStyle(color: t.muted, fontSize: 11)),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 6; i >= 0; i--) Expanded(child: _day(t, DateTime.now().subtract(Duration(days: i)))),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Glass(
          t: t,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          child: Row(
            children: [
              Expanded(child: _stat(t, 'المجموع', ar('$total'), 'صفحة')),
              _divider(t),
              Expanded(child: _stat(t, 'أطول سلسلة', ar('$best'), 'يوم')),
              _divider(t),
              Expanded(child: _stat(t, 'أفضل يوم', ar('$bestDay'), 'صفحة')),
            ],
          ),
        ),
      ],
    );
  }

  int _bestStreak() {
    final keys = Store.wird.days.keys.toList()..sort();
    var run = 0, best = 0;
    DateTime? prev;
    for (final k in keys) {
      final d = DateTime.tryParse(k);
      if (d == null) continue;
      if (d.day == 0) continue;
      final v = Store.wird.days[k] ?? 0;
      if (v <= 0) {
        run = 0;
        prev = d;
        continue;
      }
      run = (prev != null && d.difference(prev).inDays == 1) ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  Widget _divider(AppTheme t) => Container(
        width: 1,
        height: 26,
        color: t.text.withValues(alpha: 0.08),
      );

  Widget _stat(AppTheme t, String label, String value, String unit) => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  )),
              const SizedBox(width: 3),
              Text(unit, style: TextStyle(color: t.muted, fontSize: 10)),
            ],
          ),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: t.muted, fontSize: 10.5)),
        ],
      );

  Widget _day(AppTheme t, DateTime d) {
    final v = Store.wird.days[dayKey(d)] ?? 0;
    final full = v >= Store.wird.target && v > 0;
    final isToday = dayKey(d) == dayKey();
    const names = ['اث', 'ثل', 'أر', 'خم', 'جم', 'سب', 'أح'];
    return Column(
      children: [
        Text(
          names[d.weekday - 1],
          style: TextStyle(
            color: isToday ? t.gold : t.muted,
            fontSize: 10.5,
            fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        const SizedBox(height: 7),
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: full ? t.primary : Colors.transparent,
            border: Border.all(
              color: full
                  ? t.primary
                  : (isToday ? t.gold.withValues(alpha: 0.5) : t.text.withValues(alpha: 0.10)),
            ),
          ),
          child: Center(
            child: full
                ? StrokeCheck(size: 15, color: Colors.white)
                : Text(ar('$v'),
                    style: TextStyle(
                      color: v > 0 ? t.text : t.muted.withValues(alpha: 0.7),
                      fontSize: 10.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
          ),
        ),
      ],
    );
  }
}
