import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'icons.dart';
import 'theme.dart';

const _gallery = MethodChannel('com.hematechno.baseera/gallery');

/// Renders the card inside [key] to PNG bytes, flattened over [background] so the picture
/// does not arrive half transparent in another app.
Future<Uint8List?> captureCard(GlobalKey key, Color background, {double pixelRatio = 3}) async {
  final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) return null;
  final image = await boundary.toImage(pixelRatio: pixelRatio);
  final size = Size(image.width.toDouble(), image.height.toDouble());
  // شريط صغير تحت الصورة فيه حساب التطبيق: أي صورة تتحفظ من التطبيق بيبان عليها.
  final band = (size.width * 0.055).clamp(34.0, 90.0);
  final out = Size(size.width, size.height + band);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(Offset.zero & out, Paint()..color = background);
  canvas.drawImage(image, Offset.zero, Paint());
  paintHandle(canvas, out, band);
  final flat = await recorder.endRecording().toImage(out.width.round(), out.height.round());
  final data = await flat.toByteData(format: ui.ImageByteFormat.png);
  return data?.buffer.asUint8List();
}

/// حساب التطبيق اللي بيتكتب تحت أي صورة تتحفظ من التطبيق.
const String appHandle = '@basira.media';

/// بيرسم شريط الهاندل تحت الصورة. منفصل عشان يتختبر لوحده من غير ودجت.
void paintHandle(Canvas canvas, Size out, double band) {
  final tp = TextPainter(
    text: TextSpan(
      text: appHandle,
      style: TextStyle(
        color: const Color(0xFFD9B36A),
        fontSize: band * 0.46,
        fontFamily: 'Roboto',
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, Offset((out.width - tp.width) / 2, out.height - band + (band - tp.height) / 2));
}

/// Puts the picture in the phone's gallery.
Future<bool> saveImageToGallery(Uint8List bytes, String name) async {
  try {
    return await _gallery.invokeMethod<bool>('saveImage', {'bytes': bytes, 'name': name}) ?? false;
  } catch (_) {
    return false;
  }
}

/// Writes the plain text copy next to it.
Future<bool> saveTextCopy(String text, String name) async {
  try {
    return await _gallery.invokeMethod<bool>('saveText', {'text': text, 'name': name}) ?? false;
  } catch (_) {
    return false;
  }
}

/// Share and save, the way a post is handled: the card as a picture, or just the words.
/// Returns after the sheet closes; [say] shows the outcome line on the screen behind it.
Future<void> showCardShareSheet(
  BuildContext context, {
  required AppTheme t,
  required GlobalKey cardKey,
  required String text,
  required String name,
  required String note,
  required void Function(String) say,
}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _ShareSheet(t: t, note: note),
  );
  if (choice == null) return;

  if (choice == 'text') {
    await SharePlus.instance
        .share(ShareParams(text: text))
        .catchError((_) => const ShareResult('', ShareResultStatus.dismissed));
    return;
  }

  if (choice == 'saveText') {
    final ok = await saveTextCopy(text, name);
    say(ok ? 'النص اتحفظ في مجلد بصيرة' : 'مش عارف أحفظ النص، جرّب تاني');
    return;
  }

  // The two picture options share one render.
  final bytes = await captureCard(cardKey, t.bgMid);
  if (bytes == null) {
    say('مش عارف أجهّز الصورة، جرّب تاني');
    return;
  }
  if (choice == 'saveImage') {
    final ok = await saveImageToGallery(bytes, name);
    say(ok ? 'الصورة اتحفظت في معرض الصور' : 'مش عارف أحفظ في المعرض، جرّب تاني');
    return;
  }
  try {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name.png');
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], text: note));
  } catch (_) {
    // A cancelled or unavailable share sheet is not an error worth showing.
  }
}

class _ShareSheet extends StatelessWidget {
  final AppTheme t;
  final String note;
  const _ShareSheet({required this.t, required this.note});

  @override
  Widget build(BuildContext context) {
    Widget row(String id, String icon, String label, String sub) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).pop(id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: t.glass,
                    shape: BoxShape.circle,
                    border: Border.all(color: t.glassBorder),
                  ),
                  child: Center(child: AppIcon(icon, size: 18, color: t.gold)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: TextStyle(color: t.text, fontSize: 14.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(sub, style: TextStyle(color: t.muted, fontSize: 11.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: t.glassBorder),
        ),
        child: SafeArea(
          top: false,
          // Scrolls rather than clipping when the system font is large.
          child: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: Text('شارك',
                    style: TextStyle(color: t.text, fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              row('image', 'share', 'شارك الصورة', 'الكارت كصورة فيها النص'),
              row('saveImage', 'download', 'احفظ الصورة', 'تتحفظ في معرض الصور'),
              row('text', 'share', 'شارك النص', 'الكلام بس، من غير صورة'),
              row('saveText', 'download', 'احفظ النص', 'ملف نصي في مجلد بصيرة'),
              const SizedBox(height: 4),
            ],
          ),
          ),
        ),
      ),
    );
  }
}
