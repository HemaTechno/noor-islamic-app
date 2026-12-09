import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';

import 'asset_io.dart';

/// The parse, run off the UI isolate: 6236 entries is a quarter of a second on a mid-range
/// phone, and a quarter of a second is a visible freeze when the sheet is animating open.
Map<String, String> _parse(Uint8List bytes) {
  final doc = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final m = (doc['ayahs'] as Map);
  return {
    for (final e in m.entries) e.key: e.value.toString(),
  };
}

({String source, String edition}) _meta(Uint8List bytes) {
  final doc = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  return (
    source: (doc['source'] as String?) ?? '',
    edition: (doc['edition'] as String?) ?? '',
  );
}

/// The tafsir is one data file, not code. The file names its own edition and source, and
/// nothing here knows which edition it is: swapping the edition is replacing the file.
class Tafsir {
  static Map<String, String>? _ayahs;
  static String source = '';
  static String edition = '';

  static Future<void> load() async {
    if (_ayahs != null) return;
    final bytes = (await rootBundle.load('assets/tafsir.json')).buffer.asUint8List();
    if (inTestHarness()) {
      final m = _meta(bytes);
      source = m.source;
      edition = m.edition;
      _ayahs = _parse(bytes);
      return;
    }
    final meta = await compute(_meta, bytes);
    source = meta.source;
    edition = meta.edition;
    _ayahs = await compute(_parse, bytes);
  }

  /// Loads the file in the background after the first frame, so the first tafsir a person
  /// opens is already in memory instead of freezing the sheet while it parses.
  static Future<void> warm() async {
    try {
      await load();
    } catch (_) {}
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
