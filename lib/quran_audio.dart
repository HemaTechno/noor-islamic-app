import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Recitations come from the open mp3quran CDN. A surah plays streamed, or from the phone
/// once it has been downloaded — nothing else in the app needs the network.
class Reciter {
  final String id;
  final String name;
  final String base;
  const Reciter(this.id, this.name, this.base);
}

const reciters = <Reciter>[
  Reciter('ar.alafasy', 'مشاري راشد العفاسي', 'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/'),
  Reciter('ar.abdulbasitmurattal', 'عبد الباسط عبد الصمد، مرتّل', 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r3/'),
  Reciter('mq.husary', 'محمود خليل الحصري', 'https://cdn.mp3quran.net/audio/mahmoud-husary/r1/'),
  Reciter('mq.minshawi', 'محمد صديق المنشاوي', 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/'),
  Reciter('mq.maher', 'ماهر المعيقلي', 'https://cdn.mp3quran.net/audio/maher-muaiqly/r1/'),
  Reciter('ar.abdulbasitmujawwad', 'عبد الباسط عبد الصمد، مجوّد', 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r1/'),
  Reciter('ar.ahmedalajmi', 'أحمد بن علي العجمي', 'https://cdn.mp3quran.net/audio/ahmad-ajmi/r1/'),
  Reciter('ar.abdullahbasfar', 'عبد الله بصفر', 'https://cdn.mp3quran.net/audio/abdullah-basfar/r1/'),
  Reciter('mq.sudais', 'عبد الرحمن السديس', 'https://cdn.mp3quran.net/audio/abdulrahman-sudais/r1/'),
  Reciter('mq.shuraim', 'سعود الشريم', 'https://cdn.mp3quran.net/audio/saud-shuraim/r1/'),
  Reciter('mq.dosari', 'ياسر الدوسري', 'https://cdn.mp3quran.net/audio/yasser-dosari/r1/'),
  Reciter('mq.qatami', 'ناصر القطامي', 'https://cdn.mp3quran.net/audio/nasser-qatami/r1/'),
  Reciter('mq.rifai', 'هاني الرفاعي', 'https://cdn.mp3quran.net/audio/hani-rifai/r1/'),
  Reciter('mq.shatri', 'أبو بكر الشاطري', 'https://cdn.mp3quran.net/audio/abubakr-shatri/r1/'),
  Reciter('mq.ayyub', 'محمد أيوب', 'https://cdn.mp3quran.net/audio/muhammad-ayyub/r1/'),
  Reciter('mq.jibreel', 'محمد جبريل', 'https://cdn.mp3quran.net/audio/muhammad-jibreel/r1/'),
  Reciter('mq.hudhaify', 'علي الحذيفي', 'https://cdn.mp3quran.net/audio/ali-hudhaifi/r1/'),
  Reciter('mq.luhaidan', 'محمد اللحيدان', 'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/'),
  Reciter('mq.abkar', 'إدريس أبكر', 'https://cdn.mp3quran.net/audio/idrees-abkar/r1/'),
  // على أرشيف الإنترنت: ملفاته 001.mp3 … 114.mp3، والروابط اتأكدت (206/audio-mpeg).
  Reciter('ar.alaaaql', 'علاء عقل', 'https://archive.org/download/AlaaAql/'),
];

Reciter reciterById(String id) => reciters.firstWhere((r) => r.id == id, orElse: () => reciters.first);

String surahUrl(String reciterId, int n) => '${reciterById(reciterId).base}${n.toString().padLeft(3, '0')}.mp3';

class Downloads {
  static Directory? _dir;

  static Future<Directory> dir() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/quran');
    if (!await d.exists()) await d.create(recursive: true);
    _dir = d;
    return d;
  }

  static Future<String> pathFor(String reciterId, int n) async {
    final d = await dir();
    return '${d.path}/$reciterId-$n.mp3';
  }

  static Future<bool> has(String reciterId, int n) async {
    final f = File(await pathFor(reciterId, n));
    return f.exists();
  }

  static Future<void> remove(String reciterId, int n) async {
    final f = File(await pathFor(reciterId, n));
    if (await f.exists()) await f.delete();
  }

  /// The surah numbers already on the phone for this reciter.
  static Future<Set<int>> list(String reciterId) async {
    final d = await dir();
    final out = <int>{};
    for (final f in d.listSync().whereType<File>()) {
      final name = f.path.split('/').last;
      if (!name.startsWith('$reciterId-')) continue;
      final n = int.tryParse(name.substring(reciterId.length + 1).replaceAll('.mp3', ''));
      if (n != null) out.add(n);
    }
    return out;
  }

  static Future<int> count(String reciterId) async {
    final d = await dir();
    final files = d.listSync().whereType<File>().where((f) => f.path.contains('/$reciterId-')).length;
    return files;
  }

  /// Streams the file to disk. Returns the local path.
  static Future<String> fetch(String reciterId, int n, {void Function(int got, int total)? onProgress}) async {
    final path = await pathFor(reciterId, n);
    final tmp = File('$path.part');
    final client = http.Client();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(surahUrl(reciterId, n))));
      if (res.statusCode != 200) throw Exception('http ${res.statusCode}');
      final total = res.contentLength ?? 0;
      var got = 0;
      final sink = tmp.openWrite();
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        onProgress?.call(got, total);
      }
      await sink.close();
      final f = File(path);
      if (await f.exists()) await f.delete();
      await tmp.rename(path);
      return path;
    } finally {
      client.close();
    }
  }
}
