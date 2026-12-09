import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/rn_migrate.dart';
import 'package:baseera/settings.dart';

/// Rows shaped exactly like the React Native app's own AsyncStorage (see src/settings.ts,
/// src/wird.ts, src/screens/*.tsx): the same keys, the same JSON strings.
Map<String, String> oldAppRows() => {
      'settings-v4': jsonEncode({
        'theme': 'royal',
        'homeShape': 'list',
        'method': 'Egyptian',
        'madhab': 'shafi',
        'preMin': 10,
        'cityLang': 'ar',
        'alertsOn': true,
        'widget': {'bg': '#1A1245', 'alpha': 200, 'radius': 16, 'font': 'ruqaa', 'showCity': false},
        'reminders': {
          'salawat': {'on': true, 'everyMin': 30, 'from': 8, 'to': 22},
        },
      }),
      'settings-saved-at': '1765000000000',
      'wird-v1': jsonEncode({'target': 12, 'days': 30, 'streak': 7, 'best': 21}),
      'wird-group-v1': jsonEncode({'code': 'AB12', 'name': 'ختمة', 'memberId': 'm-1'}),
      'prayer-done': jsonEncode({'2026-12-08': ['fajr', 'isha']}),
      'tasbih-v2': jsonEncode({'count': 33, 'rounds': 2}),
      'salawat-v2': jsonEncode({'count': 120}),
      'quran-mark': jsonEncode({'n': 18, 'a': 10}),
      'mushaf-page': '17',
      'quran-favs': '[2,5,112]',
      'quran-audio-reciter': 'ar.alafasy',
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the old app keys land in the new app with their real types', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await isFreshInstall(), isTrue);
    final n = await migrateFromRn(rows: oldAppRows());
    expect(n, greaterThan(6));

    final sp = await SharedPreferences.getInstance();
    expect(sp.getInt('mushaf-page'), 17, reason: 'a string page number must become an int');
    expect(sp.getStringList('quran-favs'), ['2', '5', '112']);
    expect(sp.getString('quran-reciter'), 'ar.alafasy');
    expect(sp.getString('wird-v1'), contains('"streak":7'));
    expect(sp.getString('wird-group-v1'), contains('AB12'));
    expect(sp.getString('prayer-done'), contains('isha'));
    expect(await isFreshInstall(), isFalse);
  });

  test('the new app actually reads the migrated settings', () async {
    SharedPreferences.setMockInitialValues({});
    await migrateFromRn(rows: oldAppRows());
    await SettingsStore.load();
    final s = SettingsStore.current;
    expect(s.theme, 'royal');
    expect(s.homeShape, 'list');
    expect(s.preMin, 10);
    expect(s.widget.bg, '#1A1245');
    expect(s.widget.font, 'ruqaa');
    expect(s.widget.showCity, isFalse);
    expect(s.reminders.salawat.on, isTrue);
  });

  test('it never runs twice and never invents data', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await migrateFromRn(rows: {}), 0);
    expect(await migrateFromRn(rows: oldAppRows()), greaterThan(0));
    expect(await migrateFromRn(rows: oldAppRows()), 0, reason: 'the second run must do nothing');
  });

  test('a person who already used the new app is not treated as fresh', () async {
    SharedPreferences.setMockInitialValues({'settings-v4': '{"theme":"nest"}'});
    expect(await isFreshInstall(), isFalse);
  });
}
