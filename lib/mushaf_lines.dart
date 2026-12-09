import 'dart:convert';

import 'asset_io.dart';

/// One fragment of a printed line: the words of an ayah, or the ayah number that closes it.
class MushafFrag {
  final int surah;
  final int ayah;
  /// The words, or null when this fragment is the ayah number medallion.
  final String? text;

  const MushafFrag(this.surah, this.ayah, this.text);
}

/// One line of a page exactly as the Madani print sets it.
class MushafLine {
  /// 'h' surah band, 'b' basmala, 'a' ayah line.
  final String t;
  final int surah;
  /// The band's title, for 'h'.
  final String x;
  final List<MushafFrag> f;

  const MushafLine(this.t, this.surah, this.x, this.f);

  bool get isText => t == 'a';

  /// The line's words with no numbers, used to measure how wide the line runs.
  String get plain => f.where((e) => e.text != null).map((e) => e.text!).join(' ');
}

/// The 604 pages of the Madani mushaf, line by line: fifteen lines a page, the surah bands and
/// basmalas in their own slots, and the ayah numbers where the press puts them.
///
/// Built from the printed page breaks, not from wrapping ayahs to fill the screen: that is the
/// difference between a page that looks like the mushaf in his hands and one that only looks
/// like a text view.
class MushafLines {
  static List<List<MushafLine>> pages = const [];
  static bool ready = false;

  static Future<void> load() async {
    if (ready) return;
    final raw = await assetLoader('assets/mushaf_pages.json');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final out = <List<MushafLine>>[const <MushafLine>[]];
    for (final p in (data['pages'] as List)) {
      final m = p as Map<String, dynamic>;
      out.add([
        for (final l in (m['lines'] as List))
          MushafLine(
            (l as Map<String, dynamic>)['t'] as String,
            (l['s'] as int?) ?? 0,
            (l['x'] as String?) ?? '',
            [
              for (final f in ((l['f'] as List?) ?? const []))
                MushafFrag(
                  (f as List)[0] as int,
                  f[1] as int,
                  f[2] == 'n' ? null : f[2] as String,
                )
            ],
          ),
      ]);
    }
    pages = out;
    ready = true;
  }

  static List<MushafLine> of(int page) =>
      page > 0 && page < pages.length ? pages[page] : const <MushafLine>[];
}
