import 'dart:convert';

import 'package:flutter/services.dart';

/// The tafsir is one data file, not code. The file names its own edition and source, and
/// nothing here knows which edition it is: swapping the edition is replacing the file.
class Tafsir {
  static Map<String, String>? _ayahs;
  static String source = '';
  static String edition = '';

  static Future<void> load() async {
    if (_ayahs != null) return;
    final raw = await rootBundle.loadString('assets/tafsir.json');
    final doc = jsonDecode(raw) as Map<String, dynamic>;
    source = (doc['source'] as String?) ?? '';
    edition = (doc['edition'] as String?) ?? '';
    final m = (doc['ayahs'] as Map).cast<String, dynamic>();
    _ayahs = {for (final e in m.entries) e.key: e.value.toString()};
  }

  /// The tafsir of one ayah, or an empty string when the file has nothing for it.
  static Future<String> forAyah(int surah, int ayah) async {
    try {
      await load();
    } catch (_) {
      return '';
    }
    return _ayahs?['$surah:$ayah'] ?? '';
  }

  static bool get ready => _ayahs != null;
}
