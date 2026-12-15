import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'prayer.dart' show dkOf;
import 'settings.dart' show fardKeys;

/// الاستريك اليومي: اليوم بيتحسب كامل لما الفروض الخمسة تتعلّم.
/// البيانات بتتقرا من نفس مخزن «علّمت الصلاة» اللي شاشة الصلاة بتكتب فيه،
/// فمفيش مصدر تاني للحقيقة.
class Streak {
  /// عدد أيام ورا بعض لحد النهارده (أو لحد امبارح لو النهارده لسه ما كملش).
  final int current;

  /// أطول سلسلة وصلها.
  final int best;

  /// الفروض اللي اتعلّمت النهارده من ٥.
  final int today;

  /// آخر ٧ أيام، الأقدم الأول، والآخر هو النهارده.
  final List<bool> week;

  const Streak({required this.current, required this.best, required this.today, required this.week});

  bool get todayFull => today >= 5;
}

Future<Map<String, bool>> readPrayed() async {
  try {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('prayer-done');
    if (raw == null) return {};
    final j = jsonDecode(raw);
    if (j is Map) {
      return {
        for (final e in j.entries) '${e.key}': e.value == true,
      };
    }
  } catch (_) {}
  return {};
}

/// اليوم كامل لو الخمسة كلهم true.
bool dayFull(Map<String, bool> done, DateTime d) {
  final k = dkOf(d);
  for (final f in fardKeys) {
    if (done['$k-$f'] != true) return false;
  }
  return true;
}

int dayCount(Map<String, bool> done, DateTime d) {
  final k = dkOf(d);
  var n = 0;
  for (final f in fardKeys) {
    if (done['$k-$f'] == true) n++;
  }
  return n;
}

Streak computeStreak(Map<String, bool> done, DateTime now) {
  final todayFull = dayFull(done, now);
  // لو النهارده لسه ما كملش، السلسلة بتتحسب من امبارح — عشان ما تتكسرش قبل ما اليوم يخلص.
  var cursor = todayFull ? DateTime(now.year, now.month, now.day) : DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1));
  var current = 0;
  while (dayFull(done, cursor) && current < 3650) {
    current++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  // أطول سلسلة: نمشي على الأيام اللي فيها أي علامة.
  var best = 0;
  final days = <DateTime>{};
  for (final k in done.keys) {
    if (done[k] != true) continue;
    final parts = k.split('-');
    if (parts.length < 2) continue;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) continue;
    days.add(DateTime(y, m, d));
  }
  final sorted = days.toList()..sort();
  var run = 0;
  DateTime? prev;
  for (final d in sorted) {
    if (!dayFull(done, d)) continue;
    if (prev != null && d.difference(prev).inDays == 1) {
      run++;
    } else {
      run = 1;
    }
    if (run > best) best = run;
    prev = d;
  }
  if (current > best) best = current;

  final week = <bool>[];
  for (var i = 6; i >= 0; i--) {
    final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
    week.add(dayFull(done, d));
  }
  return Streak(current: current, best: best, today: dayCount(done, now), week: week);
}

/// كود الصاحب: قصير، بيتكتب بالإيد، وبيتحفظ. مش مزامنة — تبادل يدوي.
/// الشكل: BSR-<أيام>-<أفضل>
String streakCode(Streak s) => 'BSR-${s.current}-${s.best}';

String? parseStreakCode(String raw) {
  final v = raw.trim().toUpperCase().replaceAll(' ', '');
  final m = RegExp(r'^BSR-(\d{1,4})-(\d{1,4})$').firstMatch(v);
  if (m == null) return null;
  return '${int.parse(m.group(1)!)}-${int.parse(m.group(2)!)}';
}
