import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// The React Native app he already has installed keeps its data in AsyncStorage, which on Android
/// is a SQLite file inside our own app data directory. Same app id, same directory: this is our own
/// file read read-only, nothing outside the app.
///
/// The two apps already use the same key names (settings-v4, wird-v1, prayer-done, tasbih-v2,
/// mushaf-page, quran-mark, salawat-v2 …), so the migration is a copy, plus two keys that are named
/// differently and two that need their real type back (an int and a string list).
const rnMigratedFlag = 'rn-migrated-v1';

const _dbNames = ['RKStorage', 'AsyncStorage', 'AsyncStorage.sqlite'];

Future<Map<String, String>> readRnStore() async {
  String dir;
  try {
    dir = await getDatabasesPath();
  } catch (_) {
    return {};
  }
  for (final name in _dbNames) {
    final f = File(p.join(dir, name));
    if (!await f.exists()) continue;
    Database? db;
    try {
      db = await openDatabase(f.path, readOnly: true);
      final rows = await db.query('catalystLocalStorage', columns: ['key', 'value']);
      final out = <String, String>{};
      for (final r in rows) {
        final k = r['key'];
        final v = r['value'];
        if (k is String && v != null) out[k] = '$v';
      }
      if (out.isNotEmpty) return out;
    } catch (_) {
      // a locked or half-written database: try the next name, then give up quietly
    } finally {
      try {
        await db?.close();
      } catch (_) {}
    }
  }
  return {};
}

/// True when there is something to bring over and we have not already done it.
Future<bool> canOfferRnMigration() async {
  try {
    final p0 = await SharedPreferences.getInstance();
    if (p0.getBool(rnMigratedFlag) == true) return false;
    final src = await readRnStore();
    return src.containsKey('settings-v4') || src.containsKey('wird-v1');
  } catch (_) {
    return false;
  }
}

/// True when the new app has nothing of its own yet: only then may the old data be taken silently,
/// so a person who has already used this build never has it overwritten.
Future<bool> isFreshInstall() async {
  try {
    final p0 = await SharedPreferences.getInstance();
    return p0.getKeys().where((k) => k != rnMigratedFlag).isEmpty;
  } catch (_) {
    return false;
  }
}

List<String> _stringList(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    final j = jsonDecode(raw);
    if (j is List) return j.map((e) => '$e').toList();
  } catch (_) {}
  return raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
}

/// Copies the old app's data into this app's storage. `rows` is only for tests.
/// Returns how many entries landed; 0 means there was nothing to do.
Future<int> migrateFromRn({Map<String, String>? rows}) async {
  try {
    final sp = await SharedPreferences.getInstance();
    if (sp.getBool(rnMigratedFlag) == true) return 0;
    final src = rows ?? await readRnStore();
    if (src.isEmpty) return 0;
    var wrote = 0;

    Future<void> copy(String key, [String? to]) async {
      final v = src[key];
      if (v == null || v.isEmpty) return;
      await sp.setString(to ?? key, v);
      wrote++;
    }

    await copy('settings-v4');
    await copy('settings-mirror-v1');
    await copy('settings-saved-at');
    await copy('wird-v1');
    await copy('wird-group-v1');
    await copy('prayer-done');
    await copy('tasbih-v2');
    await copy('salawat-v2');
    await copy('quran-mark');
    await copy('quran-audio-reciter', 'quran-reciter');

    final page = int.tryParse(src['mushaf-page'] ?? '');
    if (page != null && page > 0) {
      await sp.setInt('mushaf-page', page);
      wrote++;
    }
    final favs = _stringList(src['quran-favs']);
    if (favs.isNotEmpty) {
      await sp.setStringList('quran-favs', favs);
      wrote++;
    }
    await sp.setBool(rnMigratedFlag, true);
    return wrote;
  } catch (_) {
    return 0;
  }
}
