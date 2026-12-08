import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/main.dart';
import 'package:baseera/settings.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'guide-seen': true});
  });

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
  }

  testWidgets('كل التابات السبعة بتفتح من غير استثناء', (tester) async {
    await SettingsStore.load();
    await phone(tester);
    await tester.pumpWidget(const BaseeraApp());
    await tester.pump(const Duration(milliseconds: 400));

    for (final label in ['القرآن', 'الأذكار', 'أدوات', 'المنبهات', 'الإعدادات', 'مرشد', 'الصلوات']) {
      await tester.tap(find.text(label).last);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'tab $label');
    }
  });

  testWidgets('السبحة بتعد', (tester) async {
    await SettingsStore.load();
    await phone(tester);
    await tester.pumpWidget(const BaseeraApp());
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('أدوات').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('الصلاة ﷺ').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('اللهم صلِّ وسلِّم على نبينا محمد ﷺ'), findsOneWidget);
    await tester.tap(find.text('٠').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('١'), findsWidgets);
  });

  testWidgets('المنبهات بتقرا من الإعدادات', (tester) async {
    await SettingsStore.load();
    await phone(tester);
    await tester.pumpWidget(const BaseeraApp());
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('المنبهات').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('أذكار الصباح'), findsOneWidget);
    expect(SettingsStore.current.reminders.morning.on, isTrue);
  });
}
