import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'asset_io.dart';

/// One line of the poem, with the slice of the recording it is said in. The timings come with
/// the content (an LRC or a JSON beside the audio); the player never guesses them from nothing.
class QasidaLine {
  final String text;
  final int startMs;
  final int endMs;
  const QasidaLine({required this.text, required this.startMs, required this.endMs});

  factory QasidaLine.fromJson(Map<String, dynamic> j) => QasidaLine(
        text: (j['text'] as String? ?? '').trim(),
        startMs: (j['start'] as num? ?? 0).toInt(),
        endMs: (j['end'] as num? ?? 0).toInt(),
      );

  Map<String, dynamic> toJson() => {'text': text, 'start': startMs, 'end': endMs};
}

/// A poem or ibtihal: what it is called, who says it, where the audio is, and its lines.
class Qasida {
  final String id;
  final String title;
  final String reciter;
  /// Asset key, a file path, or an http(s) url.
  final String audio;
  /// Asset key or a file path for the cover. Empty when there is none.
  final String cover;
  final List<QasidaLine> lines;
  /// True when the audio already sits on the phone and plays with no network.
  final bool offline;

  const Qasida({
    required this.id,
    required this.title,
    required this.reciter,
    required this.audio,
    required this.cover,
    required this.lines,
    this.offline = false,
  });

  int get lengthMs => lines.isEmpty ? 0 : lines.last.endMs;

  bool get isRemote => audio.startsWith('http');

  Qasida copyWith({String? audio, String? cover, bool? offline}) => Qasida(
        id: id,
        title: title,
        reciter: reciter,
        audio: audio ?? this.audio,
        cover: cover ?? this.cover,
        lines: lines,
        offline: offline ?? this.offline,
      );

  factory Qasida.fromJson(Map<String, dynamic> j) => Qasida(
        id: j['id'] as String,
        title: (j['title'] as String? ?? '').trim(),
        reciter: (j['reciter'] as String? ?? '').trim(),
        audio: (j['audio'] as String? ?? '').trim(),
        cover: (j['cover'] as String? ?? '').trim(),
        lines: [
          for (final l in (j['lines'] as List? ?? const []))
            QasidaLine.fromJson((l as Map).cast<String, dynamic>())
        ],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'reciter': reciter,
        'audio': audio,
        'cover': cover,
        'lines': [for (final l in lines) l.toJson()],
      };
}

/// The poems the app can play: the ones bundled with it, plus anything he saved to the phone.
/// A saved copy always wins, so a poem he downloaded plays with no network even if the bundle
/// carries the same one.
class QasidaLibrary {
  static List<Qasida> all = const [];
  static bool ready = false;

  static Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    final d = Directory(p.join(docs.path, 'qasidas'));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Where a saved poem's audio lives.
  static Future<File> audioFile(String id, String source) async {
    final d = await _dir();
    final ext = p.extension(Uri.parse(source).path);
    return File(p.join(d.path, '$id${ext.isEmpty ? '.mp3' : ext}'));
  }

  static Future<void> save(Qasida q, File audio) async {
    final d = await _dir();
    final sidecar = File(p.join(d.path, '${q.id}.json'));
    await sidecar.writeAsString(
        jsonEncode(q.copyWith(audio: audio.path, offline: true).toJson()));
    await load();
  }

  static Future<void> remove(Qasida q) async {
    final d = await _dir();
    final sidecar = File(p.join(d.path, '${q.id}.json'));
    if (await sidecar.exists()) await sidecar.delete();
    final audio = await audioFile(q.id, q.audio);
    if (await audio.exists()) await audio.delete();
    await load();
  }

  static Future<void> load() async {
    final saved = <String, Qasida>{};
    try {
      final d = await _dir();
      for (final f in d.listSync().whereType<File>()) {
        if (!f.path.endsWith('.json')) continue;
        try {
          final q = Qasida.fromJson(
              (jsonDecode(await f.readAsString()) as Map).cast<String, dynamic>());
          saved[q.id] = q.copyWith(offline: true);
        } catch (_) {}
      }
    } catch (_) {}

    final bundled = <Qasida>[];
    try {
      final raw = await assetLoader('assets/qasidas/index.json');
      for (final j in (jsonDecode(raw) as List)) {
        final q = Qasida.fromJson((j as Map).cast<String, dynamic>());
        bundled.add(saved.remove(q.id) ?? q);
      }
    } catch (_) {}
    // Anything saved that the bundle does not know about still belongs in the list.
    all = [...bundled, ...saved.values];
    ready = true;
  }
}
