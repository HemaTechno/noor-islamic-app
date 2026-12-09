import 'dart:async';

import 'package:flutter/material.dart';

import 'icons.dart';
import 'theme.dart';

/// Android's selection menu, wearing the app's own clothes: a small floating card that
/// sits above the selection, points at it with a tail, and closes the moment anything
/// else on the screen is touched.
Future<void> showAyahMenu({
  required BuildContext context,
  required AppTheme t,
  required Rect anchor,
  required String label,
  required String readLabel,
  required String tafsirLabel,
  required VoidCallback onRead,
  required VoidCallback onTafsir,
  /// «شرح»: what this ayah is and where it sits. Optional, so the menu stays two items
  /// wherever there is nothing more to say.
  String? helpLabel,
  VoidCallback? onHelp,
  /// The voice «اقرأها» will use, and how to change it. Shown on the card so the choice is
  /// visible where the reading happens, not buried in the player.
  String? reciterName,
  VoidCallback? onPickReciter,
  double gap = 14,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final media = MediaQuery.of(context);
  final done = Completer<void>();
  OverlayEntry? open;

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
  final menuH = hasReciter ? 82.0 : 52.0;
  final menuW = hasHelp ? 232.0 : 188.0;
  final place = menuPlacement(anchor, media.size, media.padding.top,
      menuW: menuW, menuH: menuH, tail: tail, gap: gap);
  final above = place.above;
  final top = place.top;
  final left = place.left;

  final entry = OverlayEntry(builder: (_) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: close,
            child: const SizedBox.expand(),
          ),
        ),
        // A wash over the chosen ayah, so it is clear what the menu is talking about.
        Positioned(
          left: anchor.left - 4,
          top: anchor.top - 3,
          width: anchor.width + 8,
          height: anchor.height + 6,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                color: t.gold.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: t.gold.withValues(alpha: 0.5)),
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
                        left: (anchor.center.dx - left - tail).clamp(8.0, menuW - 2 * tail - 8)),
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
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: _item(t, 'volume', readLabel, () {
                                close();
                                onRead();
                              }),
                            ),
                            Container(width: 1, height: 26, color: t.glassBorder),
                            Expanded(
                              child: _item(t, 'book', tafsirLabel, () {
                                close();
                                onTafsir();
                              }),
                            ),
                            if (hasHelp) ...[
                              Container(width: 1, height: 26, color: t.glassBorder),
                              Expanded(
                                child: _item(t, 'info', helpLabel!, () {
                                  close();
                                  onHelp!();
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
                        left: (anchor.center.dx - left - tail).clamp(8.0, menuW - 2 * tail - 8)),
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
