import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:baseera/location.dart';
import 'package:baseera/settings.dart';
import 'package:baseera/widget_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('refreshAlarmPlan يكتب جداول اليوم والصلاة القادمة', () async {
    SharedPreferences.setMockInitialValues({});
    // القناة الأصلية مش موجودة في الاختبار: بنسجّل واحدة صامتة.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('com.hematechno.baseera/widget'),
            (call) async => null);
    await SettingsStore.load();
    Loc.lat = 30.6;
    Loc.lon = 31.0;
    // label محسوب من الموقع نفسه
    await refreshAlarmPlan();
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString('widget-v1');
    expect(raw, isNotNull);
    final m = jsonDecode(raw!) as Map<String, dynamic>;
    print('keys: ${m.keys.toList()}');
    print('timesMs: ${m['timesMs']}');
    print('timesTomorrow: ${m['timesTomorrow']}');
    print('next: ${m['next']} nextAt: ${m['nextAt']}');
    expect(m['timesMs'], isNotNull);
    expect(m['nextAt'], isNotNull);
    final now = DateTime.now().millisecondsSinceEpoch;
    expect((m['nextAt'] as int) > now, isTrue);
  });
}
