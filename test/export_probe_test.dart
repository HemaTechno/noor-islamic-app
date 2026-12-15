import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/clock.dart';
import 'package:baseera/hijri_card.dart';
import 'package:baseera/settings.dart';
import 'package:baseera/theme.dart';

void main() {
  testWidgets('probe: card boundary to png', (tester) async {
    assetLoader = (p) async => File(p).readAsStringSync();
    testNow = DateTime(2026, 12, 9, 15, 21, 30);
    SharedPreferences.setMockInitialValues({});
    await SettingsStore.load();
    final t = themeById(SettingsStore.current.theme);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: t.bgTop,
        body: Center(
          child: SizedBox(
            width: 360,
            child: RepaintBoundary(key: key, child: HijriDateCard(t: t, now: testNow)),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    ui.Image? img;
    await tester.runAsync(() async {
      img = await boundary.toImage(pixelRatio: 2);
    });
    expect(img, isNotNull);
    ByteData? data;
    await tester.runAsync(() async {
      data = await img!.toByteData(format: ui.ImageByteFormat.png);
    });
    expect(data, isNotNull);
    await File('/downloads/probe_card.png').writeAsBytes(data!.buffer.asUint8List());
  }, timeout: const Timeout(Duration(seconds: 60)));
}
