import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;

import 'asset_io.dart';
import 'mushaf_lines.dart';

/// The whole Quran, bundled at build time (scripts/fetch-quran.mjs), so reading works offline.
/// Pages in the standard Madani mushaf, the fallback before the page data loads.
const int mushafPages = 604;

class Surah {
  final int n;
  final String name;
  final String en;
  final List<String> ayahs;
  final List<int> pages;
  final List<int> juz;
  const Surah({
    required this.n,
    required this.name,
    required this.en,
    required this.ayahs,
    required this.pages,
    required this.juz,
  });

  String get shortName => name.replaceFirst('سُورَةُ ', '');
}

const basmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

/// The bundled table carries the basmala at the head of the first ayah of most surahs.
/// The reader draws it as an unnumbered header, so it is cut off before the ayah is numbered.
const String basmalaPrefix = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ ';

/// The parse for [Quran.load], run in its own isolate.
List<Map<String, dynamic>> _parseSurahs(String raw) =>
    (jsonDecode(raw) as List).cast<Map<String, dynamic>>();

class Quran {
  static List<Surah> surahs = const [];
  static List<List<({Surah s, int a})>> pages = const [];
  static Map<int, int> firstPage = const {};
  static bool ready = false;

  static Future<void> load() async {
    if (ready) return;
    final raw = await assetLoader('assets/quran.json');
    // Parsed off the UI isolate: opening the mushaf used to parse the whole table on the
    // frame that the page appeared.
    // Off the UI isolate in the app; inline in the tests, where awaiting an isolate inside
    // the fake clock never completes.
    final list = inTestHarness() ? _parseSurahs(raw) : await compute(_parseSurahs, raw);
    surahs = [
      for (final j in list)
        Surah(
          n: j['n'] as int,
          name: j['name'] as String,
          en: j['en'] as String? ?? '',
          ayahs: (j['ayahs'] as List).cast<String>(),
          pages: ((j['pages'] as List?) ?? const []).cast<int>(),
          juz: ((j['juz'] as List?) ?? const []).cast<int>(),
        ),
    ];
    // The page count comes from the data, never a hand-typed 604: the array is
    // built to the last page the ayah table actually uses.
    var maxPage = 1;
    for (final s in surahs) {
      for (final pg in s.pages) {
        if (pg > maxPage) maxPage = pg;
      }
    }
    final p = List.generate(maxPage + 1, (_) => <({Surah s, int a})>[]);
    for (final s in surahs) {
      for (var a = 0; a < s.ayahs.length; a++) {
        final page = a < s.pages.length ? s.pages[a] : 0;
        if (page > 0 && page < p.length) p[page].add((s: s, a: a));
      }
    }
    pages = p;
    firstPage = {for (final s in surahs) s.n: (s.pages.isNotEmpty ? s.pages.first : 1)};
    // The printed line table is what the mushaf draws; the ayah table above still answers
    // where a surah starts and what an ayah says.
    await MushafLines.load();
    ready = true;
  }
}
