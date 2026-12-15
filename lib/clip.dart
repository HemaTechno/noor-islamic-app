import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'card_share.dart';

/// مقطع المشاركة: بنصوّر الكارت اللي على الشاشة، بنحمّل صوت الآية، وبنعمل فيديو ١٥ ثانية
/// ١٠٨٠×١٩٢٠ بزوم بطيء على الصورة. كله على التليفون، مفيش سيرفر.
class ClipMaker {
  /// بيرجع مسار الفيديو، أو null لو حاجة فشلت.
  static Future<String?> build({
    required GlobalKey cardKey,
    required String audioUrl,
    Color background = const Color(0xFF080B0E),
    int seconds = 15,
  }) async {
    try {
      final dir = await getTemporaryDirectory();
      final png = await captureCard(cardKey, background, pixelRatio: 3.2);
      if (png == null) return null;
      final img = File('${dir.path}/clip-card.png');
      await img.writeAsBytes(png, flush: true);

      final mp3 = File('${dir.path}/clip-audio.mp3');
      if (!await mp3.exists() || await mp3.length() < 4096) {
        final r = await http.get(Uri.parse(audioUrl)).timeout(const Duration(seconds: 45));
        if (r.statusCode != 200 || r.bodyBytes.length < 4096) return null;
        await mp3.writeAsBytes(r.bodyBytes, flush: true);
      }

      final out = File('${dir.path}/basera-clip.mp4');
      if (await out.exists()) await out.delete();
      final frames = seconds * 30;
      // الصورة ثابتة والزوم بسيط، والصوت بيتقص عند ١٥ ثانية — مقطع جاهز للريل.
      final cmd =
          "-y -loop 1 -i '${img.path}' -i '${mp3.path}' "
          "-filter_complex \"[0:v]scale=1080:1920:force_original_aspect_ratio=increase,"
          "crop=1080:1920,zoompan=z='min(zoom+0.0006,1.10)':d=$frames:s=1080x1920:fps=30,"
          "format=yuv420p[v]\" "
          "-map \"[v]\" -map 1:a -t $seconds -c:v libx264 -preset veryfast -crf 23 "
          "-c:a aac -b:a 128k -shortest '${out.path}'";
      final session = await FFmpegKit.execute(cmd);
      final code = await session.getReturnCode();
      if (!ReturnCode.isSuccess(code)) return null;
      if (!await out.exists() || await out.length() < 20000) return null;
      return out.path;
    } catch (_) {
      return null;
    }
  }
}
