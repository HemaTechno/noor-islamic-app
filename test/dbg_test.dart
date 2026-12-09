import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baseera/main.dart';

void main() {
  testWidgets('dbg', (tester) async {
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      debugPrint('FULL: ' + d.toString());
      prev?.call(d);
    };
    await tester.binding.setSurfaceSize(const Size(412, 915));
    await tester.pumpWidget(const BaseeraApp());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.text('الإعدادات').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('الويدجت').last);
    await tester.pump(const Duration(milliseconds: 400));
    debugPrint('scrollables=${find.byType(Scrollable).evaluate().length}');
    debugPrint('scsv=${find.byType(SingleChildScrollView).evaluate().length}');
    debugPrint('more=${find.text('المزيد').evaluate().length}');
    debugPrint('preview=${find.textContaining('خلال').evaluate().length}');
    final e0 = tester.takeException();
    if (e0 is FlutterError) {
      for (final d in e0.diagnostics) {
        debugPrint('DIAG: ' + d.toStringDeep());
      }
    } else {
      debugPrint('exceptions=$e0');
    }
    final more = find.text('المزيد');
    if (more.evaluate().isNotEmpty) {
      await tester.tap(more.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
    }
    debugPrint('after tap: photo=${find.text('صورة خلفية للويدجت').evaluate().length} font=${find.text('خط اسم الصلاة').evaluate().length}');
    debugPrint('after tap exceptions=${tester.takeException()}');
  });
}
