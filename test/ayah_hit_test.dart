import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:baseera/ayah_hit.dart';

/// The ayah the finger picks, on the layouts that used to go wrong: the last ayah of a line,
/// a short ayah, the number rosette, the gap between two lines, and the page margin.
void main() {
  // A right-aligned RTL page: line 1 runs from x=300 to x=20 (right to left), line 2 below it.
  const lineH = 40.0;
  // Arguments are the two ends on the x axis, in any order: an RTL line runs right to left.
  Rect line1(double a, double b) =>
      Rect.fromLTRB(math.min(a, b), 0, math.max(a, b), lineH);
  Rect line2(double a, double b) =>
      Rect.fromLTRB(math.min(a, b), lineH, math.max(a, b), lineH * 2);

  test('the last ayah of a line owns the empty space after it', () {
    final boxes = <List<Rect>>[
      [line1(300, 220)], // ayah 1
      [line1(220, 60)], // ayah 2, the last on the line
      [line2(300, 40)], // ayah 3 on the next line
    ];
    // A finger in the empty left part of line 1 belongs to ayah 2, not to the long line below.
    final hit = pickAyahAt(boxes, const Offset(30, 20));
    expect(hit, isNotNull);
    expect(hit!.index, 1);
    expect(hit.lineH, lineH);
  });

  test('a short ayah is picked, not its long neighbour', () {
    final boxes = <List<Rect>>[
      [line1(300, 120)],
      [line1(120, 96)], // a three-letter ayah
      [line1(96, 20)],
    ];
    expect(pickAyahAt(boxes, const Offset(110, 20))!.index, 1);
    expect(pickAyahAt(boxes, const Offset(98, 20))!.index, 1);
    expect(pickAyahAt(boxes, const Offset(60, 20))!.index, 2);
  });

  test('the number rosette belongs to its own ayah', () {
    // The rosette is drawn inside the ayah's box at the end of its ink.
    final boxes = <List<Rect>>[
      [line1(300, 180)],
      [line1(180, 60)], // ayah 2, its box ends with the number
    ];
    expect(pickAyahAt(boxes, const Offset(64, 20))!.index, 1);
  });

  test('a tap in the gap between two lines picks the line it was aimed at', () {
    // Two lines with a real gap between them: 0..36 and 44..80.
    final boxes = <List<Rect>>[
      [const Rect.fromLTRB(150, 0, 300, 36)],
      [const Rect.fromLTRB(20, 44, 300, 80)],
    ];
    // Just under line 1: line 1's ayah, not the long line below.
    expect(pickAyahAt(boxes, const Offset(160, 38))!.index, 0);
    // Just above line 2: line 2's ayah.
    expect(pickAyahAt(boxes, const Offset(160, 42))!.index, 1);
  });

  test('the page margin is not an ayah', () {
    final boxes = <List<Rect>>[
      [line1(300, 60)],
    ];
    expect(pickAyahAt(boxes, const Offset(600, 20)), isNull);
    expect(pickAyahAt(boxes, const Offset(20, 400)), isNull);
    expect(pickAyahAt(const [], const Offset(20, 20)), isNull);
  });

  test('an ayah that runs over two lines gives back the line that was touched', () {
    final boxes = <List<Rect>>[
      [line1(300, 20), line2(300, 180)], // one long ayah over both lines
      [line2(180, 20)],
    ];
    final first = pickAyahAt(boxes, const Offset(200, 20))!;
    expect(first.index, 0);
    expect(first.rect.top, 0, reason: 'the box must sit on the line touched');
    final second = pickAyahAt(boxes, const Offset(200, lineH + 20))!;
    expect(second.index, 0);
    expect(second.rect.top, lineH);
  });
}
