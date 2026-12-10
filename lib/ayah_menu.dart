import 'dart:async';

import 'package:flutter/material.dart';

import 'icons.dart';
import 'theme.dart';
import 'util.dart';

/// An ayah as the page paints it: which surah and ayah it is, its own text, and where it sits
/// on the screen. The menu works on these, so it can move from one ayah to the next by itself.
typedef AyahHit = ({int surah, int ayah, String text, String surahName, Rect rect});

/// The ayah card, wearing the app's own clothes.
///
/// Two things it has to do that the old one did not: it shows the ayah itself, whole, not only
/// its number, and it can be dragged from one ayah to the next — the wash over the ayah carries
/// a handle, and moving the finger moves the selection, the card following it.
Future<void> showAyahMenu({
  required BuildContext context,
  required AppTheme t,
  required List<AyahHit> ayahs,
  required int index,
  required void Function(AyahHit a) onRead,
  required void Function(AyahHit a) onTafsir,
  void Function(AyahHit a)? onHelp,
  String? helpLabel,
  String? reciterName,
  VoidCallback? onPickReciter,
  double gap = 14,
}) {
  if (ayahs.isEmpty) return Future.value();
  final overlay = Overlay.of(context, rootOverlay: true);
  final media = MediaQuery.of(context);
  final done = Completer<void>();
  OverlayEntry? open;
  var sel = index.clamp(0, ayahs.length - 1);

  void close() {
    final e = open;
    if (e == null) return;
    e.remove();
    open = null;
    if (!done.isCompleted) done.complete();
  }

  const tail = 7.0;
  final hasReciter = reciterName != null && onPickReciter != null;
  final hasHelp = helpLabel != null && onHelp != null;

  // The card's height depends on how much the ayah has to say: three lines of text, then the
  // buttons, then the reciter line. A long ayah scrolls inside its own box rather than being
  // cut off.
  const textH = 74.0;
  // +2 for the card's own hairline border, which eats into the height it is given.
  final menuH = 38 + textH + 52 + (hasReciter ? 30 : 0);
  final menuW = (media.size.width - 32).clamp(180.0, 320.0).toDouble();

  late StateSetter refresh;
  var entry = OverlayEntry(builder: (_) {
    final cur = ayahs[sel];
    final anchor = cur.rect;
    final place = menuPlacement(anchor, media.size, media.padding.top,
        menuW: menuW, menuH: menuH, tail: tail, gap: gap);
    final above = place.above;
    final top = place.top;
    final left = place.left;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: close,
            child: const SizedBox.expand(),
          ),
        ),
        // The wash over the chosen ayah. It is the handle: drag it and the selection moves to
        // the ayah the finger reaches, the card following it.
        Positioned(
          left: anchor.left - 4,
          top: anchor.top - 3,
          width: anchor.width + 8,
          height: anchor.height + 6,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) {
              final x = d.globalPosition.dx;
              var best = sel;
              var bestD = double.infinity;
              for (var i = 0; i < ayahs.length; i++) {
                final r = ayahs[i].rect;
                final dd = (r.center.dx - x).abs();
                if (dd < bestD) {
                  bestD = dd;
                  best = i;
                }
              }
              if (best != sel) {
                refresh(() => sel = best);
              }
            },
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  color: t.gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: t.gold.withValues(alpha: 0.5)),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 12,
                    height: 26,
                    margin: const EdgeInsets.only(left: 2),
                    decoration: BoxDecoration(
                      color: t.gold.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 3; i++)
                          Container(
                            width: 5,
                            height: 1,
                            margin: const EdgeInsets.symmetric(vertical: 1),
                            color: t.bgBottom.withValues(alpha: 0.75),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: left,
          top: top,
          child: Material(
            color: Colors.transparent,
            child: SizedBox(
              width: menuW,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!above)
                    Padding(
                      padding: EdgeInsets.only(
                          left: (anchor.center.dx - left - tail)
                              .clamp(8.0, menuW - 2 * tail - 8)),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: tail * 2,
                          height: tail,
                          child: CustomPaint(
                            painter: _Tail(t.gold.withValues(alpha: 0.9), up: false),
                          ),
                        ),
                      ),
                    ),
                  Container(
                    width: menuW,
                    height: menuH,
                    decoration: BoxDecoration(
                      color: t.light ? const Color(0xFFFDFBF3) : const Color(0xFF16211C),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: t.gold.withValues(alpha: 0.55)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: t.light ? 0.16 : 0.45),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // The ayah itself, whole, in the page's own hand.
                        Container(
                          height: 36 + textH,
                          padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
                          decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: t.glassBorder)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '${cur.surahName} · آية ${ar('${cur.ayah}')}',
                                    style: TextStyle(
                                        color: t.gold,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700),
                                  ),
                                  const Spacer(),
                                  // How many ayahs of this line can be picked from here.
                                  if (ayahs.length > 1)
                                    Text(
                                      'اسحب لتحديد آية تانية',
                                      style: TextStyle(color: t.muted, fontSize: 9.5),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Expanded(
                                child: SingleChildScrollView(
                                  physics: const ClampingScrollPhysics(),
                                  child: Text(
                                    cur.text,
                                    textDirection: TextDirection.rtl,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'AmiriQuran',
                                      fontSize: 16,
                                      height: 1.6,
                                      color: t.text,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: 52,
                          child: Row(
                            children: [
                              Expanded(
                                child: _item(t, 'volume', 'اقرأها', () {
                                  final a = ayahs[sel];
                                  close();
                                  onRead(a);
                                }),
                              ),
                              Container(width: 1, height: 26, color: t.glassBorder),
                              Expanded(
                                child: _item(t, 'book', 'تفسير', () {
                                  final a = ayahs[sel];
                                  close();
                                  onTafsir(a);
                                }),
                              ),
                              if (hasHelp) ...[
                                Container(width: 1, height: 26, color: t.glassBorder),
                                Expanded(
                                  child: _item(t, 'info', helpLabel!, () {
                                    final a = ayahs[sel];
                                    close();
                                    onHelp!(a);
                                  }),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (hasReciter)
                          InkWell(
                            onTap: () {
                              close();
                              onPickReciter!();
                            },
                            child: Container(
                              height: 30,
                              decoration: BoxDecoration(
                                border: Border(top: BorderSide(color: t.glassBorder)),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Row(
                                children: [
                                  AppIcon('mic', size: 13, color: t.gold),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      reciterName!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: TextDirection.rtl,
                                      style: TextStyle(color: t.muted, fontSize: 11),
                                    ),
                                  ),
                                  AppIcon('chevL', size: 12, color: t.muted),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (above)
                    Padding(
                      padding: EdgeInsets.only(
                          left: (anchor.center.dx - left - tail)
                              .clamp(8.0, menuW - 2 * tail - 8)),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: tail * 2,
                          height: tail,
                          child: CustomPaint(
                            painter: _Tail(t.gold.withValues(alpha: 0.9), up: true),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  });

  // The wash and the card both rebuild when the selection moves, so the drag needs a setter
  // from the same entry that paints them.
  final entry0 = entry;
  entry = OverlayEntry(builder: (_) {
    return StatefulBuilder(builder: (ctx, setState) {
      refresh = setState;
      return entry0.builder(ctx);
    });
  });

  open = entry;
  overlay.insert(entry);
  return done.future;
}

Widget _item(AppTheme t, String icon, String label, VoidCallback tap) {
  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: tap,
    child: SizedBox(
      height: 52,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(icon, size: 17, color: t.gold),
          const SizedBox(width: 7),
          Text(label,
              style: TextStyle(color: t.text, fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      ),
    ),
  );
}

/// The little tail that points from the card down at the selection.
class _Tail extends CustomPainter {
  final Color color;
  final bool up;
  _Tail(this.color, {required this.up});
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path();
    if (up) {
      p.moveTo(0, 0);
      p.lineTo(size.width / 2, size.height);
      p.lineTo(size.width, 0);
    } else {
      p.moveTo(0, size.height);
      p.lineTo(size.width / 2, 0);
      p.lineTo(size.width, size.height);
    }
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _Tail old) => old.color != color || old.up != up;
}

/// Where the card goes: above the selection when there is room, below it when there is
/// not, and never off the side of the screen. Pulled out so it can be tested on its own.
({bool above, double top, double left}) menuPlacement(
  Rect anchor,
  Size screen,
  double safeTop, {
  double menuW = 188,
  double menuH = 52,
  double tail = 7,
  double gap = 14,
}) {
  // The gap keeps the card and its tail clear of the letters' ascenders and marks.
  final above = anchor.top - menuH - tail - gap >= safeTop + 8;
  final top = above ? anchor.top - menuH - tail - gap : anchor.bottom + tail + gap;
  final left = (anchor.center.dx - menuW / 2).clamp(10.0, screen.width - menuW - 10.0).toDouble();
  return (above: above, top: top, left: left);
}
