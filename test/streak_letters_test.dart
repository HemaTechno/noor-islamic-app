import 'package:flutter_test/flutter_test.dart';
import 'package:baseera/prayer.dart';

void main() {
  test('the weekday letters are the right ones', () {
    // Wednesday 9 December 2026; the week runs back six days from today.
    final now = DateTime(2026, 12, 9, 12);
    final st = streakStats(const {}, now);
    final byDate = <String, String>{};
    // stats.week is ordered oldest first, so the last entry is today.
    const expectOrder = ['خ', 'ج', 'س', 'ح', 'ن', 'ث', 'ر']; // Thu .. Wed
    expect(st.week.map((w) => w.label).toList(), expectOrder);
    byDate.clear();
  });
}
