import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../quran_audio.dart';
import '../quran_full.dart';
import '../theme.dart';
import 'export_audio.dart';
import 'export_styles.dart';
import 'export_timeline.dart';

/// تصدير كليب: صوت كل آية من الشبكة، والصورة بتترسم بنفس ودجت العرض،
/// والترميز على أندرويد، والملف بيروح استوديو المستخدم.
class VideoExport {
  static const _channel = MethodChannel('com.hematechno.baseera/video');
  static const int width = 1920;
  static const int height = 1080;
  static const int fps = 30;

  static Future<bool> run({
    required BuildContext context,
    required AppTheme t,
    required FrameStyle style,
    required int surah,
    required int from,
    required int to,
    required String reciterId,
    required String? avatarAsset,
    void Function(String stage, double progress)? onProgress,
  }) async {
    final s = Quran.surahs.firstWhere((x) => x.n == surah);
    final surahName = s.name;
    final reciter = reciterById(reciterId).name;
    final ayahs = [
      for (var i = from; i <= to; i++) s.ayahs[i - 1].replaceAll('\ufeff', '').trim()
    ];

    final overlay = Overlay.of(context, rootOverlay: true);
    onProgress?.call('بنزّل التلاوة', 0.02);
    final files = await ExportAudio.fetch(
      reciterId: reciterId,
      surah: surah,
      from: from,
      to: to,
      onProgress: (p) => onProgress?.call('بنزّل التلاوة', 0.02 + p * 0.28),
    );
    final seconds = await ExportAudio.durations(files);
    if (seconds.any((d) => d <= 0.2)) return false;

    onProgress?.call('بنحضّر الكليب', 0.32);
    const style0 = TextStyle(fontFamily: 'AmiriQuran', fontSize: 58, height: 1.85);
    final frames = ExportTimeline.frames(
      ayahs: ayahs,
      seconds: seconds,
      firstAyah: from,
      ayahCount: s.ayahs.length,
      fps: fps.toDouble(),
      maxWidth: width - 300,
      style: style0,
      maxLines: 4,
    ).toList();
    if (frames.isEmpty) return false;

    final total = seconds.fold<double>(0, (a, b) => a + b);
    final name = 'بصيرة-${s.name}-$from-$to';

    final audioSeconds = await _channel.invokeMethod<double>('begin', {
      'width': width,
      'height': height,
      'fps': fps,
      'audio': files.map((f) => f.path).toList(),
      'name': 'baseera-${s.n}-$from-$to',
    });

    if ((audioSeconds ?? 0) < 0.5) return false;

    final boundary = GlobalKey();
    final notifier = ValueNotifier<FrameSpec>(frames.first);
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: -4000,
        top: 0,
        child: SizedBox(
          width: width.toDouble(),
          height: height.toDouble(),
          child: RepaintBoundary(
            key: boundary,
            child: MediaQuery(
              data: const MediaQueryData(size: Size(1920, 1080), devicePixelRatio: 1),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: ValueListenableBuilder<FrameSpec>(
                  valueListenable: notifier,
                  builder: (_, f, __) => ExportFrame(
                    t: t,
                    style: style,
                    surahName: surahName,
                    reciterName: reciter,
                    words: f.words,
                    progress: f.progress,
                    elapsed: _clock(total * f.progress),
                    avatarAsset: avatarAsset,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);

    var sent = 0;
    try {
      // أول إطار عشان الطبقة تترسم قبل ما نقراها
      await WidgetsBinding.instance.endOfFrame;
      for (var i = 0; i < frames.length; i++) {
        notifier.value = frames[i];
        await WidgetsBinding.instance.endOfFrame;
        final img = await _grab(boundary);
        if (img == null) continue;
        final bytes = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
        img.dispose();
        if (bytes == null) continue;
        await _channel.invokeMethod<bool>('frame', {'bytes': bytes.buffer.asUint8List()});
        sent++;
        if (i % 5 == 0) {
          onProgress?.call('بنسجّل الفيديو', 0.34 + 0.62 * (i / frames.length));
        }
      }
      onProgress?.call('بنحفظ الملف', 0.97);
      final saved = await _channel.invokeMethod<bool>('finish', {'name': name});
      onProgress?.call('خلص', 1);
      return saved == true && sent > 0;
    } catch (_) {
      await _channel.invokeMethod<bool>('cancel');
      return false;
    } finally {
      entry.remove();
      notifier.dispose();
    }
  }

  static Future<ui.Image?> _grab(GlobalKey key) async {
    final ro = key.currentContext?.findRenderObject();
    if (ro is! RenderRepaintBoundary) return null;
    return ro.toImage(pixelRatio: 1);
  }

  static String _clock(double seconds) {
    final s = seconds.round().clamp(0, 359999);
    final mm = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }
}
