import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/main.dart';
import 'package:baseera/store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
  }

  testWidgets('يفتح ويبني كل التابات من غير استثناء', (tester) async {
    await Store.load();
    await phone(tester);
    await tester.pumpWidget(const BaseeraApp());
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('الصلاة القادمة'), findsOneWidget);
    expect(find.text('الفجر'), findsWidgets);

    for (final label in ['القرآن', 'الورد', 'الأذكار', 'الإعدادات', 'الصلوات']) {
      await tester.tap(find.text(label).last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: 'tab $label');
    }
  });

  testWidgets('الورد بيحسب الصفحات', (tester) async {
    await Store.load();
    await phone(tester);
    await tester.pumpWidget(const BaseeraApp());
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('الورد').last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('الورد اليومي'), findsOneWidget);
    expect(find.text('من ٤ صفحات'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('wird-plus')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('من ٤ صفحات'), findsOneWidget);
    expect(find.text('فاضل ٣ صفحات'), findsOneWidget);
  });

  testWidgets('الأذكار بتفتح التصنيف', (tester) async {
    await Store.load();
    await phone(tester);
    await tester.pumpWidget(const BaseeraApp());
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('الأذكار').last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('أذكار الصباح والمساء'), findsOneWidget);
    await tester.tap(find.text('أذكار الصباح والمساء'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
