import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../audio.dart';
import '../icons.dart';
import '../loading.dart';
import '../net.dart';
import '../qasida_data.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// الابتهالات — the poems and chants he listens to. The list is the shelf; tapping one opens the
/// player, which fills the screen the way the recording app he sent does.
class QasidaView extends StatefulWidget {
  final AppTheme t;
  const QasidaView({super.key, required this.t});

  @override
  State<QasidaView> createState() => _QasidaViewState();
}

class _QasidaViewState extends State<QasidaView> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    QasidaLibrary.load().whenComplete(() {
      if (mounted) setState(() => _ready = true);
    });
  }

  Future<void> _open(int i) async {
    await Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) =>
          QasidaPlayerScreen(t: widget.t, index: i),
      transitionsBuilder: (_, anim, __, child) => SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
            .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final top = MediaQuery.of(context).padding.top + ds.bar + 22;
    if (!_ready) return Padding(padding: EdgeInsets.only(top: top), child: BaseeraLoading(t: t));
    final list = QasidaLibrary.all;
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon('volume', size: 30, color: t.muted),
                    const SizedBox(height: 12),
                    Text('مفيش ابتهالات محفوظة لسه.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: t.muted, fontSize: 13.5, height: 1.8)),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 120),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final q = list[i];
                return Glass(
                  t: t,
                  onTap: () => _open(i),
                  child: Row(
                    children: [
                      QasidaCover(t: t, q: q, size: 46, ring: 1.2),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(q.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: t.text,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(q.reciter,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: t.muted, fontSize: 12)),
                          ],
                        ),
                      ),
                      if (q.offline)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: AppIcon('download', size: 15, color: t.gold),
                        ),
                      AppIcon('chevL', size: 16, color: t.muted),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

/// The round cover with its ring. The artwork is whatever the poem ships with; with none it
/// carries the app's own mark, so the ring never sits around an empty hole.
class QasidaCover extends StatelessWidget {
  final AppTheme t;
  final Qasida q;
  final double size;
  final double ring;
  const QasidaCover(
      {super.key, required this.t, required this.q, required this.size, this.ring = 2});

  @override
  Widget build(BuildContext context) {
    Widget art;
    final c = q.cover;
    if (c.isEmpty) {
      art = Image.asset('assets/logo_mark.png', fit: BoxFit.cover);
    } else if (c.startsWith('http')) {
      art = Image.network(c, fit: BoxFit.cover);
    } else if (File(c).existsSync()) {
      art = Image.file(File(c), fit: BoxFit.cover);
    } else {
      art = Image.asset(c, fit: BoxFit.cover);
    }
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ring + 1.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: t.gold.withValues(alpha: 0.85), width: ring),
      ),
      child: ClipOval(child: art),
    );
  }
}

/// The player itself: the poem's name and voice at the top, its lines in the middle following
/// the recording, and the controls under them. Every colour comes from the app's theme.
class QasidaPlayerScreen extends StatefulWidget {
  final AppTheme t;
  final int index;
  const QasidaPlayerScreen({super.key, required this.t, required this.index});

  @override
  State<QasidaPlayerScreen> createState() => _QasidaPlayerScreenState();
}

class _QasidaPlayerScreenState extends State<QasidaPlayerScreen> {
  // Built only where there is a platform to play on: the render tests have none.
  late final AudioPlayer? _p = audioPlugin ? AudioPlayer() : null;
  StreamSubscription<Duration>? _pos;
  Timer? _tick;
  int _index = 0;
  bool _playing = false;
  bool _repeat = false;
  bool _showLyrics = true;
  bool _saving = false;
  double _saveProgress = 0;
  int _ms = 0;
  int _totalMs = 0;
  int _line = -1;

  Qasida get _q => QasidaLibrary.all[_index];
  AppTheme get t => widget.t;

  @override
  void initState() {
    super.initState();
    _index = widget.index.clamp(0, QasidaLibrary.all.length - 1);
    _totalMs = _q.lengthMs;
    final p = _p;
    if (p == null) return;
    _pos = p.onPositionChanged.listen((d) {
      if (!mounted) return;
      final ms = d.inMilliseconds;
      if ((ms - _ms).abs() < 90) return;
      setState(() {
        _ms = ms;
        _line = _lineAt(ms);
      });
    });
    // The real length of the recording wins over the last line's end: a poem with a long
    // tail should not show a bar that finishes early.
    p.onDurationChanged.listen((d) {
      if (mounted && d.inMilliseconds > 0) setState(() => _totalMs = d.inMilliseconds);
    });
    p.onPlayerComplete.listen((_) {
      if (!mounted) return;
      if (_repeat) {
        _seek(0);
        _play();
      } else {
        setState(() {
          _playing = false;
          _ms = _totalMs;
          _line = _lineAt(_ms);
        });
      }
    });
    // Loading is not a tap: the poem is ready to start the moment he presses play.
    _prepare();
  }

  @override
  void dispose() {
    _pos?.cancel();
    _tick?.cancel();
    _p?.dispose();
    super.dispose();
  }

  int _lineAt(int ms) {
    final lines = _q.lines;
    if (lines.isEmpty) return -1;
    for (var i = lines.length - 1; i >= 0; i--) {
      if (ms >= lines[i].startMs) return i;
    }
    return 0;
  }

  Future<void> _prepare() async {
    final p = _p;
    if (p == null) return;
    final q = _q;
    final ms = q.lengthMs;
    if (ms > 0) setState(() => _totalMs = ms);
    try {
      await p.setSource(await _sourceFor(q));
      final dur = await p.getDuration();
      if (mounted && dur != null && dur.inMilliseconds > 0) {
        setState(() => _totalMs = dur.inMilliseconds);
      }
    } catch (_) {}
  }

  Future<Source> _sourceFor(Qasida q) async {
    if (q.audio.startsWith('http')) return UrlSource(q.audio);
    if (q.audio.startsWith('assets/')) return AssetSource(q.audio.substring(7));
    return DeviceFileSource(q.audio);
  }

  Future<void> _play() async {
    if (!audioPlugin) {
      setState(() => _playing = true);
      return;
    }
    final p = _p;
    if (p == null) {
      setState(() => _playing = true);
      return;
    }
    try {
      await Audio.stop(); // one sound at a time: the adhan or a surah gives way
      await p.resume();
      setState(() => _playing = true);
    } catch (_) {}
  }

  Future<void> _pause() async {
    try {
      await _p?.pause();
    } catch (_) {}
    if (mounted) setState(() => _playing = false);
  }

  Future<void> _seek(int ms) async {
    final n = ms.clamp(0, _totalMs == 0 ? ms : _totalMs);
    try {
      await _p?.seek(Duration(milliseconds: n));
    } catch (_) {}
    if (mounted) {
      setState(() {
        _ms = n;
        _line = _lineAt(n);
      });
    }
  }

  Future<void> _switchTo(int i) async {
    if (i < 0 || i >= QasidaLibrary.all.length) return;
    final wasPlaying = _playing;
    try {
      await _p?.stop();
    } catch (_) {}
    setState(() {
      _index = i;
      _ms = 0;
      _line = -1;
      _playing = false;
      _totalMs = _q.lengthMs;
    });
    await _prepare();
    if (wasPlaying) await _play();
  }

  /// Save it to the phone: the audio is downloaded once and stays after the app closes, so the
  /// poem plays with no network.
  Future<void> _save() async {
    final q = _q;
    if (_saving || q.offline) return;
    setState(() {
      _saving = true;
      _saveProgress = 0;
    });
    try {
      final dir = await getTemporaryDirectory();
      final tmp = File('${dir.path}/${q.id}.part');
      final res = await getWithRetry(Uri.parse(q.audio));
      if (res == null || res.statusCode != 200) throw StateError('download');
      await tmp.writeAsBytes(res.bodyBytes);
      final dest = await QasidaLibrary.audioFile(q.id, q.audio);
      await tmp.copy(dest.path);
      await QasidaLibrary.save(q, dest);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveProgress = 1;
      });
      _toast('اتحفظت على الجهاز — هتشتغل من غير نت');
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast('مش قادر يحمّلها دلوقتي — اتأكد من الاتصال');
    }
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
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    final pad = MediaQuery.of(context).padding;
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
              _topBar(q),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(18, 6, 18, 8),
                  child: Column(
                    children: [
                      if (_showLyrics) ...[
                        _hidePill(),
                        const SizedBox(height: 10),
                        _lyricsCard(q),
                      ] else
                        _hiddenLyrics(q),
                    ],
                  ),
                ),
              ),
              _progress(total),
              const SizedBox(height: 4),
              _controls(q),
              SizedBox(height: 8 + pad.bottom),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(Qasida q) {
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
                Text(q.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: t.text, fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(q.reciter,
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
              QasidaCover(t: t, q: q, size: 58, ring: 2),
              const SizedBox(height: 6),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _save,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(q.offline ? 'check' : 'download',
                        size: 12, color: q.offline ? t.gold : t.muted),
                    const SizedBox(width: 3),
                    Text(q.offline ? 'محفوظة' : (_saving ? 'بيحمّل…' : 'حفظ'),
                        style: TextStyle(
                            color: q.offline ? t.gold : t.muted, fontSize: 10.5)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hidePill() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _showLyrics = false),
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

  Widget _hiddenLyrics(Qasida q) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          QasidaCover(t: t, q: q, size: 150, ring: 2.5),
          const SizedBox(height: 22),
          GestureDetector(
            onTap: () => setState(() => _showLyrics = true),
            child: Text('إظهار الكلمات',
                style: TextStyle(color: t.gold, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }

  Widget _lyricsCard(Qasida q) {
    final lines = q.lines;
    if (lines.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.glassBorder),
        ),
        child: Text('الكلمات هتظهر هنا لما تكون مع الملف.',
            textAlign: TextAlign.center,
            style: TextStyle(color: t.muted, fontSize: 13)),
      );
    }
    final cur = _line < 0 ? 0 : _line;
    // The card shows the line being said, with the one before and after for context, the way
    // the recording app does: the poem moves under a fixed window instead of jumping.
    final from = (cur - 1).clamp(0, lines.length - 1);
    final to = (cur + 2).clamp(0, lines.length);
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 190),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = from; i < to; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: _lineText(lines[i], i == cur),
            ),
        ],
      ),
    );
  }

  /// One line. The line being said is gold and larger; the word it has reached is underlined,
  /// worked out from where the recording is inside that line.
  Widget _lineText(QasidaLine line, bool current) {
    final base = TextStyle(
      fontFamily: 'UI',
      fontSize: current ? 21 : 16,
      height: 1.9,
      color: current ? t.text : t.muted.withValues(alpha: 0.55),
      fontWeight: current ? FontWeight.w600 : FontWeight.w400,
    );
    if (!current) {
      return Text(line.text, textAlign: TextAlign.center, style: base);
    }
    final span = (line.endMs - line.startMs).clamp(1, 1 << 30);
    final into = (_ms - line.startMs).clamp(0, span);
    final words = line.text.split(' ');
    final totalChars = line.text.replaceAll(' ', '').length.clamp(1, 1 << 30);
    final target = (into / span * totalChars).round();
    var seen = 0;
    var wordAt = 0;
    for (var i = 0; i < words.length; i++) {
      seen += words[i].length;
      if (seen >= target) {
        wordAt = i;
        break;
      }
    }
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < words.length; i++)
          Container(
            padding: const EdgeInsets.only(bottom: 2),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: i == wordAt ? t.gold : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Text('${words[i]} ', textAlign: TextAlign.center, style: base),
          ),
      ],
    );
  }

  Widget _progress(int total) {
    final frac = (_ms / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
      child: Column(
        children: [
          LayoutBuilder(builder: (ctx, box) {
            void jump(Offset local) => _seek((local.dx / box.maxWidth * total).round());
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
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      FractionallySizedBox(
                        widthFactor: frac,
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            color: t.gold,
                            borderRadius: BorderRadius.circular(2),
                          ),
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
                Text(_clock(_ms),
                    style: TextStyle(
                        color: t.muted,
                        fontSize: 11.5,
                        fontFeatures: const [FontFeature.tabularFigures()])),
                const Spacer(),
                Text('-${_clock((total - _ms).clamp(0, total))}',
                    style: TextStyle(
                        color: t.muted,
                        fontSize: 11.5,
                        fontFeatures: const [FontFeature.tabularFigures()])),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls(Qasida q) {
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
          child: Center(child: AppIcon(icon, size: iconSize, color: active ? t.gold : t.text)),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          round('share', () => _share(q)),
          round('skipNext', () => _switchTo(_index + 1)),
          // The one big control: play, in the middle, where the thumb lands.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.mediumImpact();
              if (_playing) {
                _pause();
              } else {
                _play();
              }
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
                    size: 26, color: t.light ? Colors.white : const Color(0xFF10201A)),
              ),
            ),
          ),
          round('skipPrev', () => _switchTo(_index - 1)),
          round('list', () => _queue(q)),
          round('repeat', () => setState(() => _repeat = !_repeat), active: _repeat),
        ],
      ),
    );
  }

  Future<void> _share(Qasida q) async {
    final text = '${q.title} — ${q.reciter}';
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {}
  }

  Future<void> _queue(Qasida q) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.6),
        decoration: BoxDecoration(
          color: t.light ? const Color(0xFFFBF8EE) : const Color(0xFF0F1A15),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border.all(color: t.gold.withValues(alpha: 0.35)),
        ),
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('قائمة الابتهالات',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: t.text, fontSize: 15, fontWeight: FontWeight.w700)),
            ),
            for (var i = 0; i < QasidaLibrary.all.length; i++)
              ListTile(
                dense: true,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _switchTo(i);
                },
                leading: QasidaCover(t: t, q: QasidaLibrary.all[i], size: 34, ring: 1),
                title: Text(QasidaLibrary.all[i].title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: i == _index ? t.gold : t.text, fontSize: 13.5)),
                subtitle: Text(QasidaLibrary.all[i].reciter,
                    style: TextStyle(color: t.muted, fontSize: 11)),
              ),
          ],
        ),
      ),
    );
  }
}
