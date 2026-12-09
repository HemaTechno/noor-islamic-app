import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A backup is the phone's own stored data as one JSON file: settings, wird, favourites, marks.
/// It is not encrypted, so the file is only as private as where it is put. The group membership
/// token never leaves the phone: a restored file carries the code and the name, nothing else.
const _skipKeys = {'wird-group-v1', 'backup-armed-v1', 'restore-pre-v1'};

bool _skipKey(String k) =>
    _skipKeys.contains(k) ||
    k.startsWith('onboard-') ||
    k.startsWith('perms-') ||
    k.startsWith('cache') ||
    k.contains('-cache');

Future<String> collectBackup() async {
  final p = await SharedPreferences.getInstance();
  final data = <String, Object?>{};
  for (final k in p.getKeys()) {
    if (_skipKey(k)) continue;
    final v = p.get(k);
    if (v is String) {
      if (v.length < 400000) data[k] = {'t': 's', 'v': v};
    } else if (v is bool) {
      data[k] = {'t': 'b', 'v': v};
    } else if (v is int) {
      data[k] = {'t': 'i', 'v': v};
    } else if (v is double) {
      data[k] = {'t': 'd', 'v': v};
    } else if (v is List<String>) {
      data[k] = {'t': 'l', 'v': v};
    }
  }
  // the wird record holds the member token inside it too: strip it every time
  final entry = data['wird-v1'];
  final raw = entry is Map ? entry['v'] : null;
  if (raw is String) {
    try {
      final w = jsonDecode(raw) as Map<String, dynamic>;
      final g = w['group'];
      if (g is Map) {
        w['group'] = {'code': '${g['code'] ?? ''}', 'name': '${g['name'] ?? ''}', 'memberId': '', 'lastSync': 0};
        data['wird-v1'] = {'t': 's', 'v': jsonEncode(w)};
      }
    } catch (_) {}
  }
  return jsonEncode({'app': 'baseera', 'v': 1, 'ts': DateTime.now().millisecondsSinceEpoch, 'data': data});
}

/// Writes the backup to a file the person owns and opens the share sheet with it.
Future<bool> exportBackup() async {
  try {
    final json = await collectBackup();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/baseera-backup.json');
    await f.writeAsString(json);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(f.path, mimeType: 'application/json')],
      subject: 'نسخة من بصيرة',
    ));
    return true;
  } catch (_) {
    return false;
  }
}

/// Picks a backup file and writes it back. Returns null when nothing was picked.
Future<bool?> importBackup() async {
  try {
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
    if (picked.isEmpty) return null;
    final path = picked.first.path;
    if (path == null) return null;
    final text = await File(path).readAsString();
    final j = jsonDecode(text);
    if (j is! Map || j['app'] != 'baseera' || j['data'] is! Map) return false;
    final data = j['data'] as Map;
    final p = await SharedPreferences.getInstance();
    var wrote = 0;
    for (final e in data.entries) {
      final k = '${e.key}';
      if (_skipKey(k)) continue;
      final item = e.value;
      if (item is! Map) continue;
      final v = item['v'];
      switch ('${item['t']}') {
        case 's':
          if (v is String) {
            await p.setString(k, v);
            wrote++;
          }
        case 'b':
          if (v is bool) {
            await p.setBool(k, v);
            wrote++;
          }
        case 'i':
          if (v is int) {
            await p.setInt(k, v);
            wrote++;
          }
        case 'd':
          if (v is num) {
            await p.setDouble(k, v.toDouble());
            wrote++;
          }
        case 'l':
          if (v is List) {
            await p.setStringList(k, v.map((x) => '$x').toList());
            wrote++;
          }
      }
    }
    return wrote > 0;
  } catch (_) {
    return false;
  }
}
