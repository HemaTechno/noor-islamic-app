import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/audio.dart';
import 'package:baseera/qasida_data.dart';
import 'package:baseera/screens/qasida.dart';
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
      loader.addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
    }
    await loader.load();
  }
}

void main() {
  testWidgets('المشغل: واجهة الابتهال', (tester) async {
    await _fonts();
    audioPlugin = false;
    QasidaLibrary.all = const [
      Qasida(
        id: 'demo',
        title: 'دَعِ الأَيّامَ تَفعَلُ ما تَشاءُ',
        reciter: 'الإمام الشافعي',
        audio: 'assets/qasidas/demo.mp3',
        cover: '',
        lines: [
          QasidaLine(text: 'دَعِ الأَيّامَ تَفعَلُ ما تَشاءُ', startMs: 0, endMs: 5200),
          QasidaLine(text: 'وَطِب نَفسًا إِذا حَكَمَ القَضاءُ', startMs: 5200, endMs: 10400),
          QasidaLine(text: 'وَلا تَجزَع لِحادِثَةِ اللَيالي', startMs: 10400, endMs: 15600),
          QasidaLine(text: 'فَما لِحَوادِثِ الدُنيا بَقاءُ', startMs: 15600, endMs: 20800),
        ],
      ),
    ];
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final t = themeById('nest');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'UI', useMaterial3: true,
          brightness: t.light ? Brightness.dark : Brightness.dark,
          scaffoldBackgroundColor: t.bgTop, splashFactory: NoSplash.splashFactory),
      builder: (ctx, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
            data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1)),
            child: child!),
      ),
      home: QasidaPlayerScreen(t: t, index: 0),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/qp_player.png'));
  });
}
