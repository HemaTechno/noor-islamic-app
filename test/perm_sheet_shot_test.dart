import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/notifications.dart';
import 'package:baseera/perm_sheet.dart';
import 'package:baseera/power.dart';
import 'package:baseera/theme.dart';

Future<void> _fonts() async {
  const families = {
    'UI': ['assets/fonts/UIReg.ttf', 'assets/fonts/UIBold.ttf'],
    'AmiriQuran': ['assets/fonts/AmiriQuran.ttf'],
    'Ruqaa': ['assets/fonts/Ruqaa.ttf'],
    'Amiri': ['assets/fonts/Amiri.ttf'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final path in e.value) {
      final f = File(path);
      if (!f.existsSync()) continue;
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await loader.load();
  }
}

Future<void> _shot(
  WidgetTester tester, {
  required bool n,
  required bool e,
  required bool p,
  required bool o,
  required String file,
}) async {
  notifTestOk = n;
  exactTestOk = e;
  powerTestOk = p;
  overlayTestOk = o;
  final t = themeById('dark');
  await tester.pumpWidget(
    MaterialApp(
      // مفتاح مختلف كل لقطة: من غيره فلاتر بتعيد استخدام نفس الـNavigator، والشيت القديم بيفضل فوق.
      key: ValueKey(file),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI'),
      home: Scaffold(
        backgroundColor: t.bgTop,
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showPermissionSheet(ctx, t),
                child: const Text('صلاحيات الإشعارات'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('صلاحيات الإشعارات'));
  // الحالة بتتقري async قبل الشيت، والشيت نفسه بيتحرّك من تحت، فمحتاج دورتين.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
  // تشخيص سريع: الشيت لازم يكون ظاهر بالنص الصح
  debugPrint(
    'SHEET[$file] allOk=${find.text('كل الصلاحيات مفتوحة').evaluate().length} '
    'title=${find.text('صلاحيات الأذان').evaluate().length} '
    'sheet=${find.text('إعدادات إشعارات التطبيق').evaluate().length}',
  );
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$file'),
  );
}

void main() {
  testWidgets('صلاحيات الأذان: الحالة والفتح', (tester) async {
    await _fonts();
    addTearDown(() {
      notifTestOk = null;
      exactTestOk = null;
      powerTestOk = null;
      overlayTestOk = null;
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    // ناقص: الإشعارات والمنبهات الدقيقة.
    await _shot(
      tester,
      n: false,
      e: false,
      p: true,
      o: true,
      file: '40_perm_sheet_missing.png',
    );
    // كله مفتوح: لازم برضه يفتح حاجة، وفيها زرّين للنظام.
    await _shot(
      tester,
      n: true,
      e: true,
      p: true,
      o: true,
      file: '40b_perm_sheet_all_ok.png',
    );
  });
}
