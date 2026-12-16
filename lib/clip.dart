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
      // التصوير والتحميل بيحصلوا مع بعض: التحميل بياخد وقت الشبكة والتصوير وقت
      // الجهاز، فمفيش سبب إن واحد يستنى التاني.
      final shot = captureCard(cardKey, background, pixelRatio: 3.2);
      final audio = _audio(dir, audioUrl);
      final png = await shot;
      if (png == null) return null;
      final img = File('${dir.path}/clip-card.png');
      await img.writeAsBytes(png, flush: true);

      final mp3 = await audio;
      if (mp3 == null) return null;

      final out = File('${dir.path}/basera-clip.mp4');
      if (await out.exists()) await out.delete();
      // ٢٤ كادر بدل ٣٠: نفس النعومة في الزوم البطيء، وتشفير أسرع بحوالي الخُمس.
      final fps = 24;
      final frames = seconds * fps;
      final cmd =
          "-y -loop 1 -i '${img.path}' -i '${mp3.path}' "
          "-filter_complex \"[0:v]scale=1080:1920:force_original_aspect_ratio=increase,"
          "crop=1080:1920,zoompan=z='min(zoom+0.0006,1.10)':d=$frames:s=1080x1920:fps=$fps,"
          "format=yuv420p[v]\" "
          "-map \"[v]\" -map 1:a -t $seconds -c:v libx264 -preset veryfast -tune stillimage "
          "-crf 23 -c:a aac -b:a 128k -shortest -threads 0 '${out.path}'";
      final session = await FFmpegKit.execute(cmd);
      final code = await session.getReturnCode();
      if (!ReturnCode.isSuccess(code)) return null;
      if (!await out.exists() || await out.length() < 20000) return null;
      return out.path;
    } catch (_) {
      return null;
    }
  }

  /// صوت الآية بيتحفظ لكل رابط لوحده. قبل كده كان اسم الملف واحد لكل الآيات،
  /// فالمقطع التاني كان بيطلع بصوت الأول.
  static Future<File?> _audio(Directory dir, String url) async {
    try {
      final name = url.hashCode.toUnsigned(32).toRadixString(16);
      final mp3 = File('${dir.path}/clip-audio-$name.mp3');
      if (await mp3.exists() && await mp3.length() > 4096) return mp3;
      final r = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 45));
      if (r.statusCode != 200 || r.bodyBytes.length < 4096) return null;
      await mp3.writeAsBytes(r.bodyBytes, flush: true);
      return mp3;
    } catch (_) {
      return null;
    }
  }
}
