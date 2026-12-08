import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'store.dart';

/// One small JSON file with everything the person set up: settings, wird history and the
/// prayer confirmations. Nothing leaves the phone unless they share it themselves.
class Backup {
  static Map<String, dynamic> collect() => {
        'app': 'baseera',
        'format': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'settings': Store.settings.toJson(),
        'wird': Store.wird.toJson(),
        'done': Store.done,
      };

  static Future<File> write() async {
    final dir = await getApplicationSupportDirectory();
    final f = File('${dir.path}/baseera-backup.json');
    await f.writeAsString(const JsonEncoder.withIndent('  ').convert(collect()));
    return f;
  }

  static Future<void> share() async {
    final f = await write();
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'application/json')]));
  }

  /// Returns the number of items restored, or throws with a readable reason.
  static Future<int> pickAndRestore() async {
    final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
    final path = res.isEmpty ? null : res.first.path;
    if (path == null) return -1;
    return restore(await File(path).readAsString());
  }

  static Future<int> restore(String raw) async {
    final map = jsonDecode(raw);
    if (map is! Map || map['app'] != 'baseera' || map['settings'] is! Map) {
      throw Exception('الملف ده مش نسخة احتياطية من بصيرة');
    }
    Store.settings = Settings.fromJson(Map<String, dynamic>.from(map['settings'] as Map));
    if (map['wird'] is Map) Store.wird = Wird.fromJson(Map<String, dynamic>.from(map['wird'] as Map));
    if (map['done'] is Map) {
      Store.done = {};
      (map['done'] as Map).forEach((k, v) {
        if (v is bool) Store.done['$k'] = v;
      });
    }
    await Store.saveSettings();
    await Store.saveWird();
    await Store.saveDone();
    return 1;
  }
}
