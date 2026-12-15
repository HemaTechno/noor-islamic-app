import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/boot.dart';

void main() {
  test('a hanging step does not hold the app', () async {
    var laterRan = false;
    final started = DateTime.now();
    await bootSteps([
      () => Completer<void>().future, // never completes
      () async => laterRan = true,
    ], limit: const Duration(milliseconds: 60));
    final took = DateTime.now().difference(started);
    expect(laterRan, isTrue, reason: 'the healthy step must still run');
    expect(took.inMilliseconds, lessThan(600), reason: 'took $took');
  });

  test('a throwing step does not stop the rest', () async {
    var ok = false;
    await bootSteps([
      () async => throw StateError('boom'),
      () async => ok = true,
    ], limit: const Duration(milliseconds: 60));
    expect(ok, isTrue);
  });
}
