import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'icons.dart';
import 'settings.dart';
import 'theme.dart';

/// main's widget palettes, kept in the same order.
const widgetBgColors = [
  '#10152E', '#0F1D3A', '#0B2B3A', '#1A1245', '#2A1250', '#3A1022',
  '#1B1405', '#000000', '#FFFFFF', '#0E4D3A', '#1F2937',
];
const widgetTextColors = ['#FFFFFF', '#F7F5EC', '#FFD479', '#4FE3BF', '#14231F', '#FFB3C7'];
const widgetAccentColors = ['#4FE3BF', '#8B7BFF', '#FFD479', '#FF7A9C', '#5AB0FF', '#B8F36B'];

/// #RRGGBB (or #AARRGGBB) to a Color, with a fallback so a bad value never throws.
Color hexColor(String? hex, [Color fallback = const Color(0xFF0F1D3A)]) {
  if (hex == null || hex.isEmpty) return fallback;
  var h = hex.replaceAll('#', '').trim();
  if (h.length == 6) h = 'FF$h';
  final v = int.tryParse(h, radix: 16);
  return v == null ? fallback : Color(v);
}

/// The three widget fonts: المرعي is the app's own UI face, plus رقعة and أميري.
String widgetFontFamily(String font) {
  switch (font) {
    case 'ruqaa':
      return 'Amiri';
    case 'amiri':
      return 'Amiri';
    default:
      return 'UI';
  }
}

/// White or black, whichever reads on the given colour.
Color autoTextOn(Color bg) => bg.computeLuminance() > 0.55 ? const Color(0xFF101010) : Colors.white;

/// A slider in the app's own look (main's ColorPicker slider).
class AppSlider extends StatelessWidget {
  final double value; // 0..1
  final ValueChanged<double> onChanged;
  final AppTheme t;
  const AppSlider({super.key, required this.value, required this.onChanged, required this.t});

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return LayoutBuilder(builder: (ctx, c) {
      final w = c.maxWidth;
      void set(double dx) => onChanged((dx / math.max(1, w)).clamp(0.0, 1.0));
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => set(d.localPosition.dx),
        onHorizontalDragStart: (d) => set(d.localPosition.dx),
        onHorizontalDragUpdate: (d) => set(d.localPosition.dx),
        child: SizedBox(
          height: 30,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Container(
                height: 6,
                width: w * v,
                decoration: BoxDecoration(
                  color: t.gold,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Positioned(
                left: (w * v - 9).clamp(0.0, w - 18),
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: t.gold,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black.withValues(alpha: 0.25)),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

/// The photo as the widget shows it: cover-fit, zoomed, and centred on the saved point.
/// The same arithmetic lives in BaseeraWidgets.kt (bgBitmap), so what is on screen here is
/// what ends up on the home screen.
class PhotoBox extends StatefulWidget {
  final String path;
  final double zoom;
  final double cx;
  final double cy;
  final double radius;
  final double dim;
  final bool hint;
  final AppTheme t;
  final void Function(double cx, double cy)? onMove;

  const PhotoBox({
    super.key,
    required this.path,
    required this.zoom,
    required this.cx,
    required this.cy,
    required this.t,
    this.radius = 0,
    this.dim = 0.25,
    this.hint = false,
    this.onMove,
  });

  @override
  State<PhotoBox> createState() => _PhotoBoxState();
}

class _PhotoBoxState extends State<PhotoBox> {
  Size? _nat;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PhotoBox old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _load();
  }

  Future<void> _load() async {
    setState(() => _nat = null);
    try {
      final Uint8List bytes = await File(widget.path).readAsBytes();
      final img = await decodeImageFromList(bytes);
      if (!mounted) return;
      setState(() => _nat = Size(img.width.toDouble(), img.height.toDouble()));
    } catch (_) {
      if (mounted) setState(() => _nat = Size.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nat = _nat;
    return LayoutBuilder(builder: (ctx, c) {
      final w = c.maxWidth.isFinite ? c.maxWidth : 300.0;
      final h = c.maxHeight.isFinite ? c.maxHeight : w / 2;
      if (nat == null) {
        return Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
          child: Center(child: AppIcon('sparkles', size: 20, color: widget.t.muted)),
        );
      }
      if (nat.width <= 0 || nat.height <= 0) {
        return Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      }
      final zoom = widget.zoom <= 0 ? 1.0 : widget.zoom;
      final scale = math.max(w / nat.width, h / nat.height) * zoom;
      final iw = nat.width * scale;
      final ih = nat.height * scale;
      final hx = (w / 2) / iw;
      final hy = (h / 2) / ih;
      final cx = widget.cx.clamp(math.min(hx, 0.5), math.max(1 - hx, 0.5)).toDouble();
      final cy = widget.cy.clamp(math.min(hy, 0.5), math.max(1 - hy, 0.5)).toDouble();
      final left = w / 2 - cx * iw;
      final top = h / 2 - cy * ih;

      Widget stack = ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: left,
                top: top,
                width: iw,
                height: ih,
                child: Image.file(
                  File(widget.path),
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox(),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(color: Colors.black.withValues(alpha: widget.dim)),
                ),
              ),
              if (widget.hint)
                Positioned(
                  bottom: 8,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text('اسحب الصورة لتحريكها',
                          style: TextStyle(color: Colors.white, fontSize: 11)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );

      if (widget.onMove != null) {
        stack = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (d) {
            final nx = (cx - d.delta.dx / iw).clamp(math.min(hx, 0.5), math.max(1 - hx, 0.5)).toDouble();
            final ny = (cy - d.delta.dy / ih).clamp(math.min(hy, 0.5), math.max(1 - hy, 0.5)).toDouble();
            widget.onMove!(nx, ny);
          },
          child: stack,
        );
      }
      return stack;
    });
  }
}

/// The live preview of the widget card, inside the settings screen.
/// Everything it draws comes from the settings being edited, so a change shows immediately.
class WidgetCardPreview extends StatelessWidget {
  final WidgetCfg w;
  final AppTheme t;
  final String greg;
  final String hijri;
  final String nextName;
  final String countdown;
  final String city;
  final int? temp;
  final String weatherIcon;

  const WidgetCardPreview({
    super.key,
    required this.w,
    required this.t,
    required this.greg,
    required this.hijri,
    required this.nextName,
    required this.countdown,
    required this.city,
    this.temp,
    this.weatherIcon = 'sun',
  });

  @override
  Widget build(BuildContext context) {
    final hasPhoto = w.photo != null && File(w.photo!).existsSync();
    final bg = hexColor(w.bg);
    final textC = w.auto && hasPhoto ? Colors.white : hexColor(w.text, Colors.white);
    final accent = hexColor(w.accent, const Color(0xFFD9B36A));
    final dateLine = [if (w.showGreg) greg, if (w.showHijri) hijri].where((e) => e.isNotEmpty).join('  •  ');
    final cityLine = w.showCity
        ? [city, if (w.showWeather && temp != null) '$temp°'].where((e) => e.isNotEmpty).join('  ·  ')
        : '';

    return SizedBox(
      height: 128,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(w.radius.toDouble()),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPhoto)
              PhotoBox(
                path: w.photo!,
                zoom: w.photoZoom,
                cx: w.photoX,
                cy: w.photoY,
                radius: 0,
                dim: 0,
                t: t,
              )
            else
              Container(
                color: bg.withValues(alpha: math.max(0.25, w.alpha / 255)),
              ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.38),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    borderRadius: BorderRadius.circular(w.radius.toDouble()),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (dateLine.isNotEmpty)
                    Text(
                      dateLine,
                      style: TextStyle(color: textC.withValues(alpha: 0.75), fontSize: 10.5),
                    ),
                  Text(
                    nextName,
                    style: TextStyle(
                      color: textC,
                      fontSize: 24,
                      fontFamily: widgetFontFamily(w.font),
                      fontWeight: w.font == 'almarai' ? FontWeight.w700 : FontWeight.w400,
                      height: 1.25,
                    ),
                  ),
                  if (countdown.isNotEmpty)
                    Text(
                      countdown,
                      style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  if (cityLine.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (w.showWeather && temp != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: AppIcon(weatherIcon,
                                size: 12, color: textC.withValues(alpha: 0.7)),
                          ),
                        Text(
                          cityLine,
                          style: TextStyle(color: textC.withValues(alpha: 0.7), fontSize: 11),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// معاينة بطاقة بصيرة بنفس منطق الويدجت الحقيقي: مفيش إطار، والحبر بيتكيّف،
/// والمواقيت الستة والوقت الجاي بلون الأكسنت. بتتغير مع كل اختيار في الإعدادات.
class RoofaCardPreview extends StatelessWidget {
  final WidgetCfg w;
  final AppTheme t;
  final String greg;
  final String hijri;

  const RoofaCardPreview({
    super.key,
    required this.w,
    required this.t,
    required this.greg,
    required this.hijri,
  });

  static Color _c(String s, Color fallback) {
    final h = s.replaceAll('#', '').trim();
    final v = int.tryParse(h, radix: 16);
    if (v == null) return fallback;
    return Color(h.length == 8 ? v : 0xFF000000 | v);
  }

  @override
  Widget build(BuildContext context) {
    final lightInk = w.roofaInk == 'dark';
    final ink = lightInk ? const Color(0xFF181C22) : Colors.white;
    final sub = lightInk ? const Color(0xFF22272E) : Colors.white;
    final clockInk = lightInk ? const Color(0xFF3A4046) : const Color(0xFFC4CACE);
    final bg = lightInk ? const Color(0xFFF3EEE3) : const Color(0xFF12161C);
    final accent = _c(w.roofaAccent, const Color(0xFFF2564B));
    var top = '$hijri  ·  $greg';
    if (w.roofaTop == 'greg') top = greg;
    if (w.roofaTop == 'hijri') top = hijri;
    if (w.roofaTop == 'none') top = '';
    final day = w.roofaDay == 'plain' ? 'الأربعاء' : 'الأربعـــعاء';
    const names = ['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
    const times = ['05:12', '06:33', '11:52', '14:55', '17:11', '18:29'];

    Widget col(int i) => Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                names[i],
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'UI',
                  fontSize: 8.5,
                  height: 1.1,
                  color: sub,
                  shadows: const [Shadow(color: Color(0x66000000), blurRadius: 4, offset: Offset(0, 1))],
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: EdgeInsets.symmetric(horizontal: i == 3 ? 7 : 4, vertical: 1),
                decoration: BoxDecoration(
                  color: i == 3 && w.roofaPrayer == 'pill' ? accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  times[i],
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'UI',
                    fontWeight: FontWeight.w600,
                    fontSize: 10.5,
                    height: 1.1,
                    color: i == 3 && w.roofaPrayer == 'accent' ? accent : (i == 3 && w.roofaPrayer == 'pill' ? Colors.white : sub),
                    shadows: const [Shadow(color: Color(0x66000000), blurRadius: 4, offset: Offset(0, 1))],
                  ),
                ),
              ),
            ],
          ),
        );

    return AspectRatio(
      aspectRatio: 2.05,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(w.roofaCard ? w.roofaRadius.toDouble() : 0.0),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final h = box.maxHeight;
            return Padding(
              padding: EdgeInsets.fromLTRB(10, h * 0.04, 10, h * 0.05),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (top.isNotEmpty)
                    Text(
                      top,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: TextStyle(fontFamily: 'UI', fontSize: h * 0.048, color: sub, height: 1.1),
                    ),
                  Expanded(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.topCenter,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '05:41',
                              style: TextStyle(
                                fontFamily: 'SairaCondensed',
                                fontSize: 90,
                                height: 0.86,
                                color: clockInk,
                                shadows: const [Shadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 1))],
                              ),
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              day,
                              style: TextStyle(
                                fontFamily: 'Rakkas',
                                fontSize: 54,
                                height: 1.0,
                                color: ink,
                                shadows: const [Shadow(color: Color(0x55000000), blurRadius: 5, offset: Offset(0, 1))],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(children: [for (var i = 0; i < 6; i++) col(i)]),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
