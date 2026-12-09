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
import '../export/export_styles.dart';
import '../export/video_export.dart';
import '../reciter_photos.dart';
import '../icons.dart';
import '../net.dart';
import '../player.dart';
import '../quran_full.dart';
import '../theme.dart';
import '../util.dart';
import '../quran_audio.dart' show reciterById;
import 'video_export_sheet.dart';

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
              // The hairline on the very top edge of the screen.
              Container(height: 2, color: t.gold.withValues(alpha: 0.85)),
              _topBar(),
              // The card sits right under the header, the way the recording app lays it out:
              // nothing floats in the middle of the screen.
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 0),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _showWords ? _hidePill() : _showPill(),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                  child: Align(
                    alignment: Alignment.topCenter,
                    // The card is measured around the words: it takes about a quarter of
                    // the screen at most, and shrinks to the text instead of leaving an
                    // empty box.
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: MediaQuery.of(context).size.height / 5,
                        maxHeight: MediaQuery.of(context).size.height / 4,
                      ),
                      child: _showWords ? _wordsCard() : _hiddenWords(),
                    ),
                  ),
                ),
              ),
              _progress(total),
              const SizedBox(height: 6),
              _controls(),
              SizedBox(height: 10 + pad.bottom),
            ],
          ),
        ),
      ),
    );
  }

  /// The header: the way out on one edge, the surah and its reciter in the middle, and the
  /// round artwork on the other. Laid out left to right on purpose: that is the order the
  /// reference puts them in, and it reads the same in an Arabic screen.
  Widget _topBar() {
    final name = reciterById(_reciter).name;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).maybePop();
                  },
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: t.tabBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: t.glassBorder),
                    ),
                    child: Center(child: AppIcon('chevD', size: 18, color: t.text)),
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _saveAll,
                  child: Container(
                    width: 44,
                    height: 34,
                    decoration: BoxDecoration(
                      color: t.tabBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: t.glassBorder),
                    ),
                    child: Center(
                      child: _saving
                          ? Text('${ar('$_savedCount')}/${ar('$_count')}',
                              style: TextStyle(color: t.muted, fontSize: 9.5))
                          : AppIcon('download', size: 15, color: t.muted),
                    ),
                  ),
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  children: [
                    Text('سورة ${_s.shortName}',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: t.text,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            height: 1.35)),
                    const SizedBox(height: 4),
                    Text(name,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: t.gold,
                            fontSize: 15,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
            _surahSeal(),
          ],
        ),
      ),
    );
  }

  /// The round seal where the artwork sits in the recording app: the surah's own medallion,
  /// cream inside a gold ring, with its number in the middle.
  Widget _surahSeal() {
    const cream = Color(0xFFF5EDDC);
    return Container(
      width: 84,
      height: 84,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: t.gold.withValues(alpha: 0.9), width: 2.2),
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: cream,
          border: Border.all(color: t.gold.withValues(alpha: 0.5)),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ar('${_s.n}'),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                    color: const Color(0xFF2A1F0E),
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()]),
              ),
              Text('سورة',
                  style: TextStyle(color: const Color(0xFF6B5527), fontSize: 9.5)),
            ],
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: t.tabBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: t.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon('eyeOff', size: 15, color: t.muted),
            const SizedBox(width: 7),
            Text('إخفاء الكلمات', style: TextStyle(color: t.text, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _showPill() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _showWords = true),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: t.tabBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: t.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon('info', size: 15, color: t.muted),
            const SizedBox(width: 7),
            Text('إظهار الكلمات', style: TextStyle(color: t.text, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _hiddenWords() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _surahSeal(),
          const SizedBox(height: 18),
          Text('سورة ${_s.shortName} · ${reciterById(_reciter).name}',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.muted, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _wordsCard() {
    return Container(
      width: double.infinity,
      // The card takes the room between the header and the controls, so there is no dead
      // space on the screen: the words are the subject, as in the reference.
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      decoration: BoxDecoration(
        // Lifted off the page a step, so the card reads as its own surface.
        color: Color.alphaBlend(t.gold.withValues(alpha: 0.06), t.card),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.gold.withValues(alpha: 0.28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: SingleChildScrollView(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: _ayahWords(),
              ),
            ),
          ),
          ),
          const SizedBox(height: 10),
          Text('آية ${ar('${_idx + 1}')} من ${ar('$_count')}',
              style: TextStyle(color: t.muted, fontSize: 11.5)),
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
      fontSize: 36,
      height: 1.9,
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
                      decorationThickness: 2.4)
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
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
        child: Column(
          children: [
            LayoutBuilder(builder: (ctx, box) {
              void jump(Offset local) {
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
                  height: 24,
                  child: Center(
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(
                          height: 6,
                          decoration: BoxDecoration(
                              color: t.glassBorder,
                              borderRadius: BorderRadius.circular(3)),
                        ),
                        FractionallySizedBox(
                          widthFactor: frac,
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                                color: t.gold, borderRadius: BorderRadius.circular(3)),
                          ),
                        ),
                        if (frac > 0.01)
                          FractionallySizedBox(
                            widthFactor: frac,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                width: 11,
                                height: 11,
                                decoration: BoxDecoration(
                                    color: t.gold, shape: BoxShape.circle),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 2),
            Row(
              children: [
                Text(_clock(_elapsedMs),
                    style: TextStyle(
                        color: t.muted,
                        fontSize: 12.5,
                        fontFeatures: const [FontFeature.tabularFigures()])),
                const Spacer(),
                Text('-${_clock((total - _elapsedMs).clamp(0, total))}',
                    style: TextStyle(
                        color: t.muted,
                        fontSize: 12.5,
                        fontFeatures: const [FontFeature.tabularFigures()])),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _controls() {
    Widget round(String icon, VoidCallback tap,
        {double size = 46,
        bool active = false,
        double iconSize = 19,
        VoidCallback? onLong}) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: onLong,
        onTap: () {
          HapticFeedback.selectionClick();
          tap();
        },
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: active ? t.primary.withValues(alpha: 0.30) : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
                color: active
                    ? t.primary.withValues(alpha: 0.55)
                    : t.glassBorder,
                width: 1.2),
          ),
          child: Center(
              child: AppIcon(icon, size: iconSize, color: active ? t.gold : t.text)),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            round('share', _share),
            round('download', _videoSheet, size: 42, iconSize: 18),
            round('skipNext', () => _jump(_idx + 1)),
            // The big one in the middle: the icon itself, no disc under it.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.mediumImpact();
                _toggle();
              },
              child: SizedBox(
                width: 58,
                height: 58,
                child: Center(
                  child: AppIcon(_playing ? 'pause' : 'play',
                      size: 38, color: t.text),
                ),
              ),
            ),
            round('skipPrev', () => _jump(_idx - 1)),
            // The queue and the repeat share one slot, as they do in the reference.
            Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(23),
                border: Border.all(color: t.glassBorder, width: 1.2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _surahPicker();
                    },
                    child: SizedBox(
                      width: 40,
                      height: 44,
                      child: Center(child: AppIcon('list', size: 19, color: t.text)),
                    ),
                  ),
                  Container(width: 1, height: 20, color: t.glassBorder),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _repeat = !_repeat);
                    },
                    child: SizedBox(
                      width: 40,
                      height: 44,
                      child: Center(
                          child: AppIcon('repeat',
                              size: 19, color: _repeat ? t.gold : t.text)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// الضغط المطوّل على زر المشاركة بيفتح شيت حفظ الفيديو.
  Future<void> _videoSheet() async {
    HapticFeedback.mediumImpact();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('video_style');
    var style = FrameStyle.values.firstWhere(
      (x) => x.name == saved,
      orElse: () => FrameStyle.pattern,
    );
    if (!mounted) return;
    final avatar = reciterPhoto(_reciter);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => VideoExportSheet(
        t: t,
        surahName: _s.shortName,
        reciterName: reciterById(_reciter).name,
        ayahCount: _s.ayahs.length,
        from: 1,
        to: 1,
        style: style,
        avatarAsset: avatar,
        onStyle: (st) {
          style = st;
          prefs.setString('video_style', st.name);
        },
        onClose: () => Navigator.pop(ctx),
        onExport: (a, b) {
          Navigator.pop(ctx);
          _exportVideo(a, b, style, avatar);
        },
      ),
    );
  }

  Future<void> _exportVideo(int a, int b, FrameStyle st, String? avatar) async {
    final host = context;
    final label = ValueNotifier<String>('بنجهّز');
    showDialog<void>(
      context: host,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: t.card,
          content: Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: t.gold),
              ),
              const SizedBox(width: 14),
              ValueListenableBuilder<String>(
                valueListenable: label,
                builder: (_, v, __) => Text(v, style: TextStyle(color: t.text, fontSize: 14)),
              ),
            ],
          ),
        ),
      ),
    );
    final ok = await VideoExport.run(
      context: host,
      t: t,
      style: st,
      surah: _s.n,
      from: a,
      to: b,
      reciterId: _reciter,
      avatarAsset: avatar,
      onProgress: (stage, p) => label.value = stage,
    );
    if (host.mounted) Navigator.of(host, rootNavigator: true).pop();
    if (!host.mounted) return;
    ScaffoldMessenger.of(host).showSnackBar(SnackBar(
      content: Text(
        ok ? 'الفيديو اتحفظ في استوديو الصور' : 'مقدرتش أحفظ الفيديو، جرّب تاني',
        style: TextStyle(color: t.text, fontSize: 13.5),
      ),
      backgroundColor: t.card,
    ));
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
