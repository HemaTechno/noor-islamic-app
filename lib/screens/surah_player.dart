import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio.dart';
import '../ayah_audio.dart';
import '../icons.dart';
import '../net.dart';
import '../player.dart';
import '../quran_full.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import '../quran_audio.dart' show reciterById;

/// The recitation, read: one surah, ayah by ayah, with its words on the screen following the
/// voice. It plays from the per-ayah recordings, so the ayah on screen is always the ayah being
/// said — no guessing from a single long file.
class SurahPlayerScreen extends StatefulWidget {
  final AppTheme t;
  final int surah;
  final String reciterId;
  const SurahPlayerScreen(
      {super.key, required this.t, required this.surah, required this.reciterId});

  @override
  State<SurahPlayerScreen> createState() => _SurahPlayerScreenState();
}

class _SurahPlayerScreenState extends State<SurahPlayerScreen> {
  // Built only where there is a platform to play on: the render tests have none.
  late final AudioPlayer? _p = audioPlugin ? AudioPlayer() : null;
  StreamSubscription<Duration>? _pos;
  StreamSubscription<void>? _done;

  int _surah = 1;
  int _idx = 0;
  int _posMs = 0;
  bool _playing = false;
  bool _repeat = false;
  bool _showWords = true;
  bool _saving = false;
  int _savedCount = 0;
  bool _ready = false;

  /// How long each ayah of this surah in this voice lasts. Measured once, then kept: the
  /// progress bar needs a whole for the whole surah.
  final Map<int, int> _ms = {};

  AppTheme get t => widget.t;
  String get _reciter => widget.reciterId;
  Surah get _s => Quran.surahs[_surah - 1];
  int get _count => _s.ayahs.length;

  @override
  void initState() {
    super.initState();
    _surah = widget.surah.clamp(1, 114);
    _boot();
  }

  @override
  void dispose() {
    _pos?.cancel();
    _done?.cancel();
    _p?.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString('ayah-times:$_reciter:$_surah');
    if (raw != null) {
      try {
        for (final e in (jsonDecode(raw) as Map).entries) {
          final k = int.tryParse('${e.key}');
          final v = (e.value as num?)?.toInt();
          if (k != null && v != null && v > 0) _ms[k] = v;
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _ready = true);
    final p = _p;
    if (p == null) return;
    _pos = p.onPositionChanged.listen((d) {
      if (!mounted) return;
      final ms = d.inMilliseconds;
      if ((ms - _posMs).abs() < 80) return;
      setState(() => _posMs = ms);
    });
    _done = p.onPlayerComplete.listen((_) => _advance());
    await _prepare();
  }

  Future<void> _remember() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('ayah-times:$_reciter:$_surah',
        jsonEncode({for (final e in _ms.entries) '${e.key}': e.value}));
  }

  String _url(int i) => AyahAudio.urlFor(_reciter, _surah, i + 1);

  Future<File> _localFile(int i) async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/quran_ayahs/$_reciter');
    if (!await d.exists()) await d.create(recursive: true);
    final name = '${_surah.toString().padLeft(3, '0')}${(i + 1).toString().padLeft(3, '0')}.mp3';
    return File('${d.path}/$name');
  }

  /// The clip for one ayah: the copy on the phone when it has been saved, the network otherwise.
  Future<Source> _source(int i) async {
    final f = await _localFile(i);
    if (await f.exists()) return DeviceFileSource(f.path);
    return UrlSource(_url(i));
  }

  Future<void> _prepare({bool play = false}) async {
    final p = _p;
    if (p == null) return;
    try {
      await p.setSource(await _source(_idx));
      final d = await p.getDuration();
      if (d != null && d.inMilliseconds > 0) {
        _ms[_idx] = d.inMilliseconds;
        await _remember();
      }
      if (play) await p.resume();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _toggle() async {
    final p = _p;
    if (p == null) {
      setState(() => _playing = !_playing);
      return;
    }
    if (_playing) {
      await p.pause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    try {
      // One voice at a time: the adhan, a preview or the background player gives way.
      await Audio.stop();
      quranPlayer?.stop(); // the background player hands the voice over
      await p.resume();
      if (mounted) setState(() => _playing = true);
    } catch (_) {}
  }

  Future<void> _advance() async {
    if (_idx + 1 < _count) {
      setState(() {
        _idx++;
        _posMs = 0;
      });
      await _prepare(play: _playing || _repeat);
      if (mounted) setState(() => _playing = true);
      return;
    }
    if (_repeat) {
      setState(() {
        _idx = 0;
        _posMs = 0;
      });
      await _prepare(play: true);
      return;
    }
    if (mounted) setState(() => _playing = false);
  }

  Future<void> _jump(int i) async {
    if (i < 0 || i >= _count) return;
    final wasPlaying = _playing;
    try {
      await _p?.stop();
    } catch (_) {}
    setState(() {
      _idx = i;
      _posMs = 0;
      _playing = false;
    });
    await _prepare(play: wasPlaying);
    if (wasPlaying && mounted) setState(() => _playing = true);
  }

  /// Total length of the surah: the ayahs already measured, plus an estimate for the rest so
  /// the bar is honest from the first second instead of sitting at zero.
  int get _totalMs {
    var sum = 0;
    var unknownChars = 0;
    var knownMs = 0;
    var knownChars = 0;
    for (var i = 0; i < _count; i++) {
      final d = _ms[i];
      final len = _s.ayahs[i].replaceAll(' ', '').length;
      if (d != null) {
        sum += d;
        knownMs += d;
        knownChars += len;
      } else {
        unknownChars += len;
      }
    }
    final perChar = knownChars > 0 ? knownMs / knownChars : 78.0;
    return sum + (unknownChars * perChar).round();
  }

  int get _elapsedMs {
    var sum = 0;
    for (var i = 0; i < _idx; i++) {
      sum += _ms[i] ?? 0;
    }
    return sum + _posMs;
  }

  /// Save the whole surah: every ayah's clip on the phone, so it plays with no network and
  /// keeps following the words.
  Future<void> _saveAll() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _savedCount = 0;
    });
    var saved = 0;
    for (var i = 0; i < _count; i++) {
      try {
        final f = await _localFile(i);
        if (!await f.exists()) {
          final res = await getWithRetry(Uri.parse(_url(i)));
          if (res == null || res.statusCode != 200) continue;
          await f.writeAsBytes(res.bodyBytes);
        }
        saved++;
      } catch (_) {}
      if (mounted) setState(() => _savedCount = saved);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    _toast(saved == _count
        ? 'السورة اتحفظت على الجهاز — هتشتغل من غير نت'
        : 'اتحفظ $saved من ${ar('$_count')} آية، جرّب تاني للباقي');
  }

  void _toast(String msg) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(msg, style: TextStyle(color: t.text, fontSize: 13)),
      backgroundColor: t.light ? const Color(0xFFFDFBF3) : const Color(0xFF16211C),
      duration: const Duration(seconds: 3),
      behavior: SnackBarBehavior.floating,
    ));
  }

  String _clock(int ms) {
    final total = (ms / 1000).round().clamp(0, 359999);
    return '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
  }

  String get _ayahText {
    var text = _s.ayahs[_idx].replaceAll('\ufeff', '').trim();
    if (_idx == 0 && _s.n != 1 && text.startsWith(basmalaPrefix)) {
      text = text.substring(basmalaPrefix.length).trim();
    }
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).padding;
    if (!_ready) {
      return Scaffold(backgroundColor: t.bgTop, body: const SizedBox());
    }
    final total = _totalMs == 0 ? 1 : _totalMs;
    return Scaffold(
      backgroundColor: t.bgTop,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [t.bgTop, t.bgBottom],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _topBar(),
              Expanded(
                child: LayoutBuilder(builder: (ctx, box) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight - 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: _showWords
                            ? [_hidePill(), const SizedBox(height: 10), _wordsCard()]
                            : [_hiddenWords()],
                      ),
                    ),
                  );
                }),
              ),
              _progress(total),
              const SizedBox(height: 4),
              _controls(),
              SizedBox(height: 8 + pad.bottom),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    final name = reciterById(_reciter).name;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 14, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).maybePop();
            },
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: t.tabBg,
                shape: BoxShape.circle,
                border: Border.all(color: t.glassBorder),
              ),
              child: AppIcon('chevD', size: 17, color: t.text),
            ),
          ),
          const Spacer(),
          Expanded(
            flex: 4,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Text('سورة ${_s.shortName}',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: t.text, fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.gold, fontSize: 12.5)),
              ],
            ),
          ),
          const Spacer(),
          Column(
            children: [
              _surahSeal(),
              const SizedBox(height: 6),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _saveAll,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(_saving ? 'download' : 'download', size: 12, color: t.muted),
                    const SizedBox(width: 3),
                    Text(_saving ? '${ar('$_savedCount')}/${ar('$_count')}' : 'حفظ',
                        style: TextStyle(color: t.muted, fontSize: 10.5)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The round seal where the artwork sits in the recording app: the surah's number inside a
  /// gold ring, with its name in the middle.
  Widget _surahSeal() {
    return Container(
      width: 62,
      height: 62,
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: t.gold.withValues(alpha: 0.85), width: 2),
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: t.primary.withValues(alpha: 0.18),
          border: Border.all(color: t.gold.withValues(alpha: 0.4)),
        ),
        child: Center(
          child: Text(
            ar('${_s.n}'),
            textDirection: TextDirection.ltr,
            style: TextStyle(
                color: t.gold,
                fontSize: 21,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
      ),
    );
  }

  Widget _hidePill() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _showWords = false),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: t.tabBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: t.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon('eyeOff', size: 13, color: t.muted),
            const SizedBox(width: 6),
            Text('إخفاء الكلمات',
                style: TextStyle(color: t.muted, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }

  Widget _hiddenWords() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: [
          Container(
            width: 170,
            height: 170,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: t.gold.withValues(alpha: 0.85), width: 2.5),
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.primary.withValues(alpha: 0.16),
                border: Border.all(color: t.gold.withValues(alpha: 0.4)),
              ),
              child: Center(
                child: Text('سورة ${_s.shortName}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: 'AmiriQuran', color: t.gold, fontSize: 22)),
              ),
            ),
          ),
          const SizedBox(height: 22),
          GestureDetector(
            onTap: () => setState(() => _showWords = true),
            child: Text('إظهار الكلمات',
                style: TextStyle(color: t.gold, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  Widget _wordsCard() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 140),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('آية ${ar('${_idx + 1}')} من ${ar('$_count')}',
              style: TextStyle(color: t.muted, fontSize: 11.5)),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 330),
            child: SingleChildScrollView(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: _ayahWords(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The ayah being said, its words running under the voice: the word the recitation has
  /// reached carries the gold underline.
  Widget _ayahWords() {
    final text = _ayahText;
    final words = text.split(' ');
    final dur = _ms[_idx] ?? 4000;
    final frac = dur <= 0 ? 0.0 : (_posMs / dur).clamp(0.0, 1.0);
    final chars = text.replaceAll(' ', '').length.clamp(1, 1 << 30);
    final target = (frac * chars).round();
    var seen = 0;
    var wordAt = 0;
    for (var i = 0; i < words.length; i++) {
      seen += words[i].length;
      if (seen >= target) {
        wordAt = i;
        break;
      }
    }
    final base = TextStyle(
      fontFamily: 'AmiriQuran',
      fontSize: 23,
      height: 2.0,
      color: t.text,
    );
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < words.length; i++)
            TextSpan(
              text: i == words.length - 1 ? words[i] : '${words[i]} ',
              style: i == wordAt
                  ? base.copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: t.gold,
                      decorationThickness: 2.2)
                  : base,
            ),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    );
  }

  Widget _progress(int total) {
    final frac = (_elapsedMs / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
      child: Column(
        children: [
          LayoutBuilder(builder: (ctx, box) {
            void jump(Offset local) {
              // The bar moves through the surah, so a tap moves to the ayah under it.
              final at = (local.dx / box.maxWidth * total).round();
              var acc = 0;
              for (var i = 0; i < _count; i++) {
                final d = _ms[i] ?? 0;
                if (at <= acc + d) {
                  _jump(i);
                  return;
                }
                acc += d;
              }
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => jump(d.localPosition),
              onHorizontalDragUpdate: (d) => jump(d.localPosition),
              child: SizedBox(
                height: 22,
                child: Center(
                  child: Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: [
                      Container(
                        height: 3,
                        decoration: BoxDecoration(
                            color: t.glassBorder,
                            borderRadius: BorderRadius.circular(2)),
                      ),
                      FractionallySizedBox(
                        widthFactor: frac,
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                              color: t.gold, borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(_clock(_elapsedMs),
                      style: TextStyle(
                          color: t.muted,
                          fontSize: 11.5,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ),
                const Spacer(),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text('-${_clock((total - _elapsedMs).clamp(0, total))}',
                      style: TextStyle(
                          color: t.muted,
                          fontSize: 11.5,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls() {
    Widget round(String icon, VoidCallback tap,
        {double size = 40, bool active = false, double iconSize = 17}) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          tap();
        },
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: active ? t.primary.withValues(alpha: 0.30) : t.tabBg,
            shape: BoxShape.circle,
            border: Border.all(
                color: active ? t.primary.withValues(alpha: 0.55) : t.glassBorder),
          ),
          child: Center(
              child: AppIcon(icon, size: iconSize, color: active ? t.gold : t.text)),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          round('share', _share),
          round('skipNext', () => _jump(_idx + 1)),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.mediumImpact();
              _toggle();
            },
            child: Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    t.gold.withValues(alpha: 0.95),
                    t.gold.withValues(alpha: 0.65),
                  ],
                ),
              ),
              child: Center(
                child: AppIcon(_playing ? 'pause' : 'play',
                    size: 26,
                    color: t.light ? Colors.white : const Color(0xFF10201A)),
              ),
            ),
          ),
          round('skipPrev', () => _jump(_idx - 1)),
          round('list', _surahPicker),
          round('repeat', () => setState(() => _repeat = !_repeat), active: _repeat),
        ],
      ),
    );
  }

  Future<void> _share() async {
    try {
      await SharePlus.instance.share(ShareParams(
          text: 'سورة ${_s.shortName} — ${reciterById(_reciter).name}'));
    } catch (_) {}
  }

  Future<void> _surahPicker() async {
    final id = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
        decoration: BoxDecoration(
          color: t.light ? const Color(0xFFFBF8EE) : const Color(0xFF0F1A15),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border.all(color: t.gold.withValues(alpha: 0.35)),
        ),
        child: ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: Quran.surahs.length,
          itemBuilder: (_, i) {
            final s = Quran.surahs[i];
            final on = i + 1 == _surah;
            return ListTile(
              dense: true,
              onTap: () => Navigator.of(ctx).pop(i + 1),
              leading: Text(ar('${s.n}'),
                  style: TextStyle(color: t.muted, fontSize: 12.5)),
              title: Text(s.shortName,
                  style: TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: 17,
                      color: on ? t.gold : t.text)),
            );
          },
        ),
      ),
    );
    if (id == null || !mounted) return;
    try {
      await _p?.stop();
    } catch (_) {}
    setState(() {
      _surah = id;
      _idx = 0;
      _posMs = 0;
      _playing = false;
      _ms.clear();
    });
    await _boot();
  }
}
