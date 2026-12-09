import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/wird.dart';

/// The wird buttons (+1 / +2 / +5 and undo) go through addPages. This proves the number
/// actually changes, that it is written to storage, that undo goes back, that it never goes
/// below zero, and that the streak follows the pages.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('addPages changes the number and saves it', () async {
    SharedPreferences.setMockInitialValues({});
    var w = await loadWird();
    expect(w.pagesOn(todayKey()), 0);

    w = await addPages(w, 1);
    expect(w.pagesOn(todayKey()), 1, reason: '+1 must add a page');
    w = await addPages(w, 2);
    expect(w.pagesOn(todayKey()), 3, reason: '+2 on top of 1');
    w = await addPages(w, 5);
    expect(w.pagesOn(todayKey()), 8, reason: '+5 on top of 3');

    // Reload from storage: the number has to survive closing the app.
    final again = await loadWird();
    expect(again.pagesOn(todayKey()), 8, reason: 'the count must persist');

    // Undo, and never below zero.
    var back = await addPages(again, -8);
    expect(back.pagesOn(todayKey()), 0, reason: 'undo goes back to zero');
    back = await addPages(back, -3);
    expect(back.pagesOn(todayKey()), 0, reason: 'it must never go negative');
  });

  test('the streak follows the pages against the target', () async {
    SharedPreferences.setMockInitialValues({});
    var w = await loadWird();
    final target = w.target;
    w = await addPages(w, target - 1);
    expect(w.streak, 0, reason: 'a page short of the target is not a day');
    w = await addPages(w, 1);
    expect(w.streak, 1, reason: 'hitting the target starts the streak');
    expect(w.best, 1, reason: 'best follows the streak');
  });
}
