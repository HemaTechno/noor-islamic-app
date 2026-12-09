// The QA line: every piece of text has to clear 4.5:1 against the surface it sits on.
// This walks all eight palettes so a new colour cannot quietly drop below it.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/theme.dart';

double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double ratio(Color fg, Color bg) {
  final a = _lum(fg), b = _lum(bg);
  return (max(a, b) + 0.05) / (min(a, b) + 0.05);
}

/// Flattens a translucent colour onto what is behind it, the way the screen shows it.
Color over(Color fg, Color bg) => Color.from(
      alpha: 1,
      red: fg.r * fg.a + bg.r * (1 - fg.a),
      green: fg.g * fg.a + bg.g * (1 - fg.a),
      blue: fg.b * fg.a + bg.b * (1 - fg.a),
    );

void main() {
  test('every palette reads at 4.5:1 or better', () {
    for (final t in themes) {
      final bg = t.bgMid;
      final card = over(t.card, bg);
      final pairs = <String, List<Color>>{
        'text/bg': [t.text, bg],
        'muted/bg': [t.muted, bg],
        'text/card': [t.text, card],
        'muted/card': [t.muted, card],
        'gold/bg': [t.gold, bg],
        'gold/card': [t.gold, card],
        'primary/bg': [t.primary, bg],
        'primary/card': [t.primary, card],
      };
      pairs.forEach((name, c) {
        final r = ratio(over(c[0], c[1]), c[1]);
        expect(r, greaterThanOrEqualTo(4.5),
            reason: '${t.id} $name = ${r.toStringAsFixed(2)}:1');
      });
    }
  });
}
