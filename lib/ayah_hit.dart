import 'dart:ui';

/// Which ayah a long-press lands on, worked out from the boxes the text was actually painted
/// in. Pure geometry, so the awkward cases can be tested without a screen:
///
///  * the last ayah of a line owns the empty space after it, up to half a character or so;
///  * a short ayah is still the nearest ink on its own line;
///  * the ayah rosette is inside its ayah's box, so tapping the number selects that ayah;
///  * a tap in the gap between two lines picks the line it was aimed at, not a neighbour
///    further along the other line;
///  * a tap in the page margin is not a tap on an ayah.
///
/// [boxesPerAyah] is one list of painted boxes per ayah, in reading order. The result is the
/// index into that list, the rect of the ayah's own ink on the line that was touched, and
/// that line's height.
({int index, Rect rect, double lineH})? pickAyahAt(
  List<List<Rect>> boxesPerAyah,
  Offset local, {
  double slack = 24,
}) {
  if (boxesPerAyah.isEmpty) return null;

  // 1. The line the finger is on: a box holding the point wins, else the nearest band.
  double? bandTop;
  double? bandBottom;
  var bestGap = double.infinity;
  for (final boxes in boxesPerAyah) {
    for (final b in boxes) {
      if (local.dy >= b.top && local.dy <= b.bottom) {
        bandTop = b.top;
        bandBottom = b.bottom;
        bestGap = 0;
        break;
      }
      final gap = local.dy < b.top ? b.top - local.dy : local.dy - b.bottom;
      if (gap < bestGap) {
        bestGap = gap;
        bandTop = b.top;
        bandBottom = b.bottom;
      }
    }
    if (bestGap == 0) break;
  }
  if (bandTop == null || bandBottom == null) return null;
  // A finger is wider than a line: the gap above and below a line is still that line.
  if (bestGap > (bandBottom - bandTop) + 16) return null;

  // 2. On that line, the ayah whose ink is nearest horizontally.
  int? hit;
  var bestDx = double.infinity;
  Rect? hitRect;
  for (var i = 0; i < boxesPerAyah.length; i++) {
    var left = double.infinity, right = -double.infinity;
    var top = double.infinity, bottom = -double.infinity;
    var onLine = false;
    for (final b in boxesPerAyah[i]) {
      // Only boxes that really sit on this line: a box that merely touches its edge belongs
      // to the line above or below, and taking it would hand the tap to a neighbour.
      if (b.bottom <= bandTop + 1 || b.top >= bandBottom - 1) continue;
      onLine = true;
      if (b.left < left) left = b.left;
      if (b.right > right) right = b.right;
      if (b.top < top) top = b.top;
      if (b.bottom > bottom) bottom = b.bottom;
    }
    if (!onLine) continue;
    final dx = local.dx < left
        ? left - local.dx
        : (local.dx > right ? local.dx - right : 0.0);
    if (dx < bestDx) {
      bestDx = dx;
      hit = i;
      hitRect = Rect.fromLTRB(left, top, right, bottom);
    }
  }
  if (hit == null || hitRect == null) return null;
  // On the line itself, the empty space after the last ayah still belongs to that ayah: that
  // is the "ayah at the end of the line" case he taps all the time. Off the line, the finger
  // has to be near the ink. Either way the page margin is not an ayah.
  final limit = bestGap == 0 ? (bandBottom - bandTop) * 1.9 : slack;
  if (bestDx > limit) return null;
  return (index: hit, rect: hitRect, lineH: bandBottom - bandTop);
}
