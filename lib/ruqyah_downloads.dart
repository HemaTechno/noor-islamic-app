import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'ruqyah_data.dart';

/// تنزيل مقاطع الرقية للأوفلاين: كل مقطع ملف واحد في مجلد التطبيق،
/// ولو الملف موجود بيتشغّل من التليفون بدل الشبكة.
class RuqyahDownloads {
  static Directory? _dir;

  static Future<Directory> dir() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/ruqyah');
    if (!await d.exists()) await d.create(recursive: true);
    _dir = d;
    return d;
  }

  static Future<String> pathFor(String id) async {
    final d = await dir();
    return '${d.path}/$id.mp3';
  }

  static Future<bool> has(String id) async {
    final f = File(await pathFor(id));
    return await f.exists() && await f.length() > 1024;
  }

  static Future<Set<String>> list() async {
    final d = await dir();
    final out = <String>{};
    for (final f in d.listSync().whereType<File>()) {
      final name = f.path.split('/').last;
      if (!name.endsWith('.mp3')) continue;
      out.add(name.substring(0, name.length - 4));
    }
    return out;
  }

  static Future<void> remove(String id) async {
    final f = File(await pathFor(id));
    if (await f.exists()) await f.delete();
  }

  /// ينزّل المقطع ويحفظه باسمه. بيرجع true لو بقى على التليفون.
  /// التنزيل بيتم في ملف مؤقت وبعدين بيتنقل، فلو النت قطع ما بيسيبش ملف ناقص.
  static Future<bool> download(
    RuqyahTrack t, {
    void Function(double progress)? onProgress,
  }) async {
    final target = await pathFor(t.id);
    final tmp = File('$target.part');
    try {
      final client = http.Client();
      try {
        final req = http.Request('GET', Uri.parse(t.url));
        final res = await client.send(req);
        if (res.statusCode < 200 || res.statusCode >= 300) return false;
        final total = res.contentLength ?? 0;
        var got = 0;
        final sink = tmp.openWrite();
        try {
          await for (final chunk in res.stream) {
            sink.add(chunk);
            got += chunk.length;
            if (total > 0) onProgress?.call((got / total).clamp(0.0, 1.0));
          }
        } finally {
          await sink.flush();
          await sink.close();
        }
      } finally {
        client.close();
      }
      if (!await tmp.exists() || await tmp.length() < 1024) return false;
      await tmp.rename(target);
      onProgress?.call(1);
      return true;
    } catch (_) {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
      return false;
    }
  }
}
