// The card must never run off the screen or sit on top of the ayah it points at.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/ayah_menu.dart';

void main() {
  const screen = Size(400, 800);

  test('a selection with room above gets the card above it', () {
    final p = menuPlacement(const Rect.fromLTWH(120, 500, 160, 30), screen, 24);
    expect(p.above, isTrue);
    expect(p.top, lessThan(500));
    expect(p.left, greaterThanOrEqualTo(10));
  });

  test('a selection near the top gets the card below it', () {
    final p = menuPlacement(const Rect.fromLTWH(120, 40, 160, 30), screen, 24);
    expect(p.above, isFalse);
    expect(p.top, greaterThan(70));
  });

  test('the card stays inside the screen at both edges', () {
    final left = menuPlacement(const Rect.fromLTWH(0, 500, 40, 30), screen, 24);
    expect(left.left, greaterThanOrEqualTo(10));
    final right = menuPlacement(const Rect.fromLTWH(380, 500, 20, 30), screen, 24);
    expect(right.left + 188, lessThanOrEqualTo(390));
  });
}
