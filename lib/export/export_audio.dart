import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../quran_full.dart';

/// صوت التصدير: ملف لكل آية من شبكة Islamic Network (cdn.islamic.network).
/// ملف لكل آية معناه إن حدود الآيات مضبوطة، مش مقصوصة بالتخمين من ملف سورة كامل.
///
/// الشروط اللي بنمشي عليها (alquran.cloud/terms-and-conditions): الاستخدام
/// شخصي/تعليمي، والتلاوة نفسها حقوقها لأصحابها، وبيطلبوا إننا نخزّن الصوت عندنا.
/// التطبيق مجاني ومن غير إعلانات، ولو بقى تجاري الموضوع ده لازم يتراجع.
class ExportAudio {
  static const _host = 'https://cdn.islamic.network/quran/audio';

  /// رقم الآية في المصحف كله، لأن الملفات متسمّاة بيه.
  static int globalAyah(int surah, int ayah) {
    var n = 0;
    for (final s in Quran.surahs) {
      if (s.n == surah) break;
      n += s.ayahs.length;
    }
    return n + ayah;
  }

  /// معرّفات Islamic Network للقراء. اللي مش موجود بيرجع للعفاسي.
  static const _editions = <String, String>{
    'ar.alafasy': 'ar.alafasy',
    'ar.abdulbasitmurattal': 'ar.abdulbasitmurattal',
    'ar.abdulbasitmujawwad': 'ar.abdulbasitmujawwad',
    'mq.husary': 'ar.husary',
    'mq.minshawi': 'ar.minshawi',
    'mq.maher': 'ar.mahermuaiqly',
    'mq.sudais': 'ar.abdurrahmaansudais',
    'mq.shuraim': 'ar.saoodshuraym',
    'mq.hudhaify': 'ar.hudhaify',
    'mq.ayyub': 'ar.muhammadayyoub',
    'ar.ahmedalajmi': 'ar.ahmedajamy',
    'mq.jibreel': 'ar.muhammadjibreel',
    'ar.abdullahbasfar': 'ar.abdullahbasfar',
    'mq.qatami': 'ar.nasseralqatami',
    'mq.rifai': 'ar.hanirifai',
    'mq.shatri': 'ar.abubakrshaatree',
  };

  static String editionFor(String reciterId) => _editions[reciterId] ?? 'ar.alafasy';

  /// الجودات المتاحة مش واحدة لكل قارئ، فبنجرب بالترتيب وبنفتكر اللي اشتغل.
  static const _rates = [128, 64, 192, 32];
  static final _rateOf = <String, int>{};

  static Future<int> _rate(String edition) async {
    final known = _rateOf[edition];
    if (known != null) return known;
    for (final r in _rates) {
      final res = await http.head(Uri.parse('$_host/$r/$edition/1.mp3'));
      if (res.statusCode == 200) {
        _rateOf[edition] = r;
        return r;
      }
    }
    _rateOf[edition] = 128;
    return 128;
  }

  /// بينزّل الآيات ويخزّنها. بيرجّع الملفات بالترتيب.
  static Future<List<File>> fetch({
    required String reciterId,
    required int surah,
    required int from,
    required int to,
    void Function(double progress)? onProgress,
  }) async {
    final edition = editionFor(reciterId);
    final rate = await _rate(edition);
    final dir = Directory('${(await getTemporaryDirectory()).path}/export-audio');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final out = <File>[];
    final n = to - from + 1;
    for (var i = 0; i < n; i++) {
      final ayah = from + i;
      final g = globalAyah(surah, ayah);
      final f = File('${dir.path}/$edition-$g.mp3');
      if (!f.existsSync() || f.lengthSync() < 2048) {
        final res = await http.get(Uri.parse('$_host/$rate/$edition/$g.mp3'));
        if (res.statusCode != 200) throw Exception('http ${res.statusCode} للآية $ayah');
        f.writeAsBytesSync(res.bodyBytes);
      }
      out.add(f);
      onProgress?.call((i + 1) / n);
    }
    return out;
  }

  static const _channel = MethodChannel('com.hematechno.baseera/video');

  /// مدة كل ملف بالثانية، من أندرويد نفسه.
  static Future<List<double>> durations(List<File> files) async {
    final list = await _channel.invokeMethod<List<dynamic>>('durations', {
      'paths': files.map((f) => f.path).toList(),
    });
    return [for (final d in list ?? const []) (d as num).toDouble()];
  }
}
