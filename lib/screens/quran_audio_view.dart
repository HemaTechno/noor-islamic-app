import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../loading.dart';
import '../audio.dart';
import '../icons.dart';
import '../player.dart';
import '../widget_bridge.dart';
import '../motion.dart';
import '../quran_audio.dart';
import '../reciter_picker.dart';
import 'video_export_sheet.dart';
import '../export/export_styles.dart';
import '../export/video_export.dart';
import '../reciter_photos.dart';
import '../quran_full.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import '../clock.dart';
import '../quran_data.dart' as qd;

/// Render tests only: shows the player bar with a fake position, without a player.
int? quranTestPlaying;

/// Render hook: shows the whole-mushaf download panel at a fixed point.
({int done, int total})? quranTestBulk;

/// تلاوة — السور كاملة بصوت تسعتاشر شيخ، تسمعها أون لاين أو تنزّلها على الجهاز.
class QuranAudioView extends StatefulWidget {
  final AppTheme t;
  final int? initialSurah;
  const QuranAudioView({super.key, required this.t, this.initialSurah});

  @override
  State<QuranAudioView> createState() => _QuranAudioViewState();
}

class _QuranAudioViewState extends State<QuranAudioView> {
  QuranPlayer? _player;
  final List<StreamSubscription> _subs = [];

  String _reciter = reciters.first.id;
  Set<int> _downloaded = {};
  final Map<int, double> _busy = {};
  final List<int> _favs = [];
  bool _onlyFav = false;
  int _cur = 0;
  bool _playing = false;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  int? _sleepAt;
  Timer? _sleepTick;
  bool _bulk = false;
  int _lastWidgetPush = 0;
  bool _stopBulk = false;
  ({int done, int total})? _bulkAt;

  @override
  void initState() {
    super.initState();
    _boot();
    final fake = quranTestPlaying;
    if (fake != null) {
      _cur = fake;
      _playing = true;
      _dur = const Duration(seconds: 212);
      _pos = const Duration(seconds: 47);
    }
    final fakeBulk = quranTestBulk;
    if (fakeBulk != null) {
      _bulk = true;
      _bulkAt = fakeBulk;
    }
    if (!audioPlugin) return;
    final p = quranPlayer;
    if (p == null) return;
    _player = p;
    _subs.add(p.positions.listen((v) {
      if (mounted) setState(() => _pos = v);
      _pushWidget();
    }));
    _subs.add(p.durations.listen((d) {
      if (d != null && mounted) setState(() => _dur = d);
    }));
    _subs.add(p.playingStream.listen((v) {
      if (mounted) setState(() => _playing = v);
      _pushWidget(force: true);
    }));
    _subs.add(p.mediaItem.listen((m) {
      final n = m?.extras?['n'];
      final rec = m?.extras?['reciter'];
      if (n is int && mounted) setState(() => _cur = n);
      // The widget's reciter buttons change the voice without this screen: follow them.
      if (rec is String && rec != _reciter) {
        if (mounted) setState(() => _reciter = rec);
        Downloads.list(rec).then((d) {
          if (mounted) setState(() => _downloaded = d);
        });
      }
      _pushWidget(force: true);
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _sleepTick?.cancel();
    super.dispose();
  }

  Future<void> _boot() async {
    final p = await SharedPreferences.getInstance();
    final r = p.getString('quran-reciter');
    final f = p.getStringList('quran-favs');
    Set<int> dl = {};
    try {
      dl = await Downloads.list(_reciter);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      if (r != null && reciters.any((x) => x.id == r)) _reciter = r;
      if (f != null) _favs.addAll(f.map(int.tryParse).whereType<int>());
      _downloaded = dl;
    });
    if (widget.initialSurah != null) _play(widget.initialSurah!);
  }

  void _setReciter(String id) async {
    HapticFeedback.selectionClick();
    setState(() => _reciter = id);
    final p = await SharedPreferences.getInstance();
    await p.setString('quran-reciter', id);
    Set<int> dl = {};
    try {
      dl = await Downloads.list(id);
    } catch (_) {}
    if (mounted) setState(() => _downloaded = dl);
  }

  void _toggleFav(int n) async {
    HapticFeedback.selectionClick();
    setState(() {
      if (_favs.contains(n)) {
        _favs.remove(n);
      } else {
        _favs.add(n);
      }
    });
    final p = await SharedPreferences.getInstance();
    await p.setStringList('quran-favs', _favs.map((e) => '$e').toList());
  }

  Future<void> _play(int n) async {
    HapticFeedback.selectionClick();
    final name = Quran.surahs[n - 1].name;
    final pl = _player;
    if (pl == null) {
      if (mounted) setState(() => _cur = n);
      return;
    }
    try {
      await pl.playAll(reciter: _reciter, startIndex: n - 1, downloaded: _downloaded);
      if (!mounted) return;
      setState(() {
        _cur = n;
        _pos = Duration.zero;
        _dur = Duration.zero;
      });
      // the sleep timer keeps running across surahs; nothing else to do here
      debugPrint('playing $name');
    } catch (_) {
      if (!mounted) return;
      _toast('مش قادر يشغّل السورة دي، اتأكد من النت وجرّب تاني');
    }
  }

  Future<void> _toggle() async {
    HapticFeedback.selectionClick();
    final pl = _player;
    if (pl == null) return;
    if (_playing) {
      await pl.pause();
    } else {
      await pl.play();
    }
  }

  Future<void> _stop() async {
    await _player?.stop();
    _player?.setSleepTimer(null);
    if (!mounted) return;
    setState(() {
      _cur = 0;
      _pos = Duration.zero;
      _dur = Duration.zero;
      _playing = false;
    });
  }

  void _next() {
    final pl = _player;
    if (pl != null) {
      pl.skipToNext();
      return;
    }
    final n = _cur == 0 ? 1 : (_cur % qd.surahs.length) + 1;
    _play(n);
  }

  void _prev() {
    final pl = _player;
    if (pl != null) {
      pl.skipToPrevious();
      return;
    }
    final n = _cur <= 1 ? qd.surahs.length : _cur - 1;
    _play(n);
  }

  void _seekFraction(double f) {
    final d = _dur.inMilliseconds;
    if (d <= 0) return;
    _player?.seek(Duration(milliseconds: (d * f.clamp(0.0, 1.0)).round()));
  }

  void _setSleep(int minutes) {
    HapticFeedback.selectionClick();
    _sleepTick?.cancel();
    if (minutes <= 0) {
      setState(() => _sleepAt = null);
      _player?.setSleepTimer(null);
      return;
    }
    setState(() => _sleepAt = clockNow().millisecondsSinceEpoch + minutes * 60000);
    // the service owns the timer, so it still stops after the app is closed
    _player?.setSleepTimer(Duration(minutes: minutes));
    _sleepTick = Timer.periodic(const Duration(seconds: 15), (tm) {
      final at = _sleepAt;
      if (at == null) return;
      if (clockNow().millisecondsSinceEpoch >= at) {
        tm.cancel();
        if (mounted) setState(() => _sleepAt = null);
      } else if (mounted) {
        setState(() {});
      }
    });
  }

  Future<void> _save(int n) async {
    HapticFeedback.selectionClick();
    setState(() => _busy[n] = 0.01);
    try {
      await Downloads.fetch(_reciter, n, onProgress: (got, total) {
        if (total <= 0 || !mounted) return;
        setState(() => _busy[n] = (got / total).clamp(0.01, 1.0));
      });
      final dl = await Downloads.list(_reciter);
      if (mounted) setState(() => _downloaded = dl);
    } catch (_) {
      if (mounted) _toast('تعذّر التحميل، اتأكد إنك أون لاين وجرّب تاني');
    } finally {
      if (mounted) setState(() => _busy.remove(n));
    }
  }

  Future<void> _removeDl(int n) async {
    final ok = await _confirm('تحذف التحميل؟', 'السورة هتتشال من الجهاز، وتقدر تنزّلها تاني في أي وقت.', 'احذف');
    if (ok != true) return;
    await Downloads.remove(_reciter, n);
    final dl = await Downloads.list(_reciter);
    if (mounted) setState(() => _downloaded = dl);
  }

  Future<void> _bulkDownload() async {
    if (_bulk) {
      _stopBulk = true;
      return;
    }
    final left = qd.surahs.length - _downloaded.length;
    if (left <= 0) {
      _toast('كل السور محفوظة على الجهاز للشيخ ده');
      return;
    }
    final ok = await _confirm(
      'تحميل المصحف كامل؟',
      'هينزّل ${ar(left)} سورة للشيخ ده. الحجم كبير (حوالي ٥٠٠ ميجا أو أكتر)، فيُفضّل واي فاي ومساحة فاضية. تقدر توقفه في أي وقت.',
      'ابدأ التحميل',
    );
    if (ok != true) return;
    _stopBulk = false;
    setState(() {
      _bulk = true;
      _bulkAt = (done: 0, total: left);
    });
    var done = 0;
    for (var n = 1; n <= qd.surahs.length; n++) {
      if (_stopBulk) break;
      if (_downloaded.contains(n)) continue;
      try {
        await Downloads.fetch(_reciter, n);
        done++;
        if (mounted) setState(() => _bulkAt = (done: done, total: left));
      } catch (_) {
        // a single surah failing must not kill the whole run
      }
    }
    final dl = await Downloads.list(_reciter);
    if (mounted) {
      setState(() {
        _bulk = false;
        _bulkAt = null;
        _downloaded = dl;
      });
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(msg, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13)),
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<bool?> _confirm(String title, String body, String action) {
    final t = widget.t;
    return showDialog<bool>(
      context: context,
      builder: (c) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: t.glassBorder)),
          title: Text(title, style: TextStyle(color: t.text, fontSize: 17, fontWeight: FontWeight.w700)),
          content: Text(body, style: TextStyle(color: t.muted, fontSize: 13.5, height: 1.7)),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text('إلغاء', style: TextStyle(color: t.muted))),
            TextButton(onPressed: () => Navigator.of(c).pop(true), child: Text(action, style: TextStyle(color: t.gold))),
          ],
        ),
      ),
    );
  }

  String get _recName => reciters.firstWhere((r) => r.id == _reciter, orElse: () => reciters.first).name;

  String _fmt(Duration d) {
    final s = d.inSeconds < 0 ? 0 : d.inSeconds;
    // Arabic-Indic digits, like the rest of the app's numbers.
    return '${ar('${s ~/ 60}')}:${ar((s % 60).toString().padLeft(2, '0'))}';
  }

  /// The recitation widget only needs a refresh every few seconds, not on every tick.
  void _pushWidget({bool force = false}) {
    if (!audioPlugin) return;
    final now = clockNow().millisecondsSinceEpoch;
    if (!force && now - _lastWidgetPush < 5000) return;
    _lastWidgetPush = now;
    final n = _cur;
    if (n <= 0 || n > Quran.surahs.length) return;
    final pct = _dur.inMilliseconds > 0 ? (_pos.inMilliseconds / _dur.inMilliseconds).clamp(0.0, 1.0) : 0.0;
    pushQuranNow(
      title: Quran.surahs[n - 1].name,
      reciter: _recName,
      playing: _playing,
      progress: pct,
      posMs: _pos.inMilliseconds,
      durMs: _dur.inMilliseconds,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final list = _onlyFav ? Quran.surahs.where((s) => _favs.contains(s.n)).toList() : Quran.surahs;
    final cur = _cur > 0 && _cur <= Quran.surahs.length ? Quran.surahs[_cur - 1] : null;

    return Stack(
      children: [
        ListView(
          primary: false,
          padding: EdgeInsets.fromLTRB(16, topPad(context) + ds.bar + 30, 16, _cur > 0 ? 260 : 170),
          children: [
            Glass(
              t: t,
              strong: true,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(cur == null ? 'تلاوة القرآن' : (_playing ? 'يُشغَّل الآن' : 'متوقف مؤقتًا'),
                      style: TextStyle(color: t.muted, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(cur == null ? 'اختر سورة للاستماع' : cur.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(_recName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.gold, fontSize: 13.5)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      Chip2('كل السور', t: t, on: !_onlyFav, onTap: () => setState(() => _onlyFav = false)),
                      Chip2(_favs.isEmpty ? 'المفضلة' : 'المفضلة · ${ar(_favs.length)}',
                          t: t, on: _onlyFav, onTap: () => setState(() => _onlyFav = true)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      AppIcon('clock', size: 14, color: _sleepAt != null ? t.gold : t.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _sleepAt != null
                              ? 'هيقف بعد ${ar((( _sleepAt! - clockNow().millisecondsSinceEpoch) / 60000).ceil().clamp(1, 999))} د'
                              : 'مؤقت النوم',
                          style: TextStyle(color: _sleepAt != null ? t.gold : t.muted, fontSize: 12.5),
                        ),
                      ),
                      for (final m in const [15, 30, 60])
                        GestureDetector(
                          onTap: () => _setSleep(m),
                          child: Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: t.glass,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: t.glassBorder),
                            ),
                            child: Text(ar(m), style: TextStyle(color: t.text, fontSize: 12)),
                          ),
                        ),
                      if (_sleepAt != null)
                        GestureDetector(
                          onTap: () => _setSleep(0),
                          child: Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: AppIcon('close', size: 12, color: t.muted),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => _pickReciter(t),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: t.glass,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.glassBorder),
                ),
                child: Row(
                  children: [
                    Text('‹', style: TextStyle(color: t.gold, fontSize: 18)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('القارئ', style: TextStyle(color: t.muted, fontSize: 11.5)),
                          const SizedBox(height: 2),
                          Text(_recName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: t.gold, fontSize: 15.5, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            // While a download is running the panel below carries the stop button, so the
            // outline button steps out instead of saying the same thing twice.
            if (!(_bulk && _bulkAt != null))
            GestureDetector(
              onTap: _bulkDownload,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.gold),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppIcon('download', size: 16, color: t.gold),
                    const SizedBox(width: 8),
                    Text(
                      _bulk && _bulkAt != null
                          ? 'إيقاف التحميل · ${ar(_bulkAt!.done)}/${ar(_bulkAt!.total)}'
                          : 'تحميل المصحف كامل',
                      style: TextStyle(color: t.gold, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
            if (_bulk && _bulkAt != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: t.glass,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.glassBorder),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34,
                      height: 34,
                      child: BaseeraLoading(t: t, progress: _bulkAt!.total == 0 ? 0 : _bulkAt!.done / _bulkAt!.total, size: 34),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('بنزّل المصحف كامل',
                              style: TextStyle(color: t.text, fontSize: 13.5)),
                          const SizedBox(height: 2),
                          Text(
                            '${ar('${_bulkAt!.done}')} من ${ar('${_bulkAt!.total}')} سورة · '
                            '${ar('${_bulkAt!.total == 0 ? 0 : ((_bulkAt!.done / _bulkAt!.total) * 100).round()}')}٪',
                            style: TextStyle(color: t.muted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: _bulkDownload,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: t.gold.withValues(alpha: 0.5)),
                        ),
                        child: Text('وقف', style: TextStyle(color: t.gold, fontSize: 12.5)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 30),
                child: Text('لسه مفيش سور في المفضلة. اضغط على النجمة جنب أي سورة.',
                    textAlign: TextAlign.center, style: TextStyle(color: t.muted, fontSize: 13)),
              ),
            for (final s in list) _row(t, s),
          ],
        ),
        if (cur != null) _playerBar(t, cur),
      ],
    );
  }

  /// The clip sheet: the same export the full-screen player used to carry, opened from the bar.
  Future<void> _videoSheet(Surah s) async {
    HapticFeedback.mediumImpact();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('video_style');
    var style = FrameStyle.values.firstWhere(
      (x) => x.name == saved,
      orElse: () => FrameStyle.pattern,
    );
    if (!mounted) return;
    final avatar = reciterPhoto(_reciter);
    final t = widget.t;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => VideoExportSheet(
        t: t,
        surahName: plainName(s.shortName),
        reciterName: reciterById(_reciter).name,
        ayahCount: s.ayahs.length,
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
          _exportVideo(s, a, b, style, avatar);
        },
      ),
    );
  }

  Future<void> _exportVideo(Surah s, int a, int b, FrameStyle st, String? avatar) async {
    final host = context;
    final t = widget.t;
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
                  child: CircularProgressIndicator(strokeWidth: 2, color: t.gold)),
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
      surah: s.n,
      from: a,
      to: b,
      reciterId: _reciter,
      avatarAsset: avatar,
      onProgress: (stage, p) => label.value = stage,
    );
    if (host.mounted) Navigator.of(host, rootNavigator: true).pop();
    if (!host.mounted) return;
    ScaffoldMessenger.of(host).showSnackBar(SnackBar(
      content: Text(ok ? 'الفيديو اتحفظ في استوديو الصور' : 'مقدرتش أحفظ الفيديو، جرّب تاني',
          style: TextStyle(color: t.text, fontSize: 13.5)),
      backgroundColor: t.card,
    ));
  }

  Widget _row(AppTheme t, Surah s) {
    final p = _busy[s.n];
    final dl = _downloaded.contains(s.n);
    final playing = _cur == s.n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Glass(
        t: t,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: () => _play(s.n),
        color: playing ? t.primary.withValues(alpha: 0.18) : null,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: playing ? t.primary.withValues(alpha: 0.3) : t.glass,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: playing ? t.primary.withValues(alpha: 0.5) : t.glassBorder),
              ),
              child: Text(ar(s.n),
                  style: TextStyle(color: playing ? t.gold : t.gold, fontSize: 14, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onLongPress: dl ? () => _removeDl(s.n) : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plainName(s.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontFamily: 'UI',
                            fontWeight: FontWeight.w600,
                            color: playing ? t.gold : t.text,
                            fontSize: 16.5)),
                    const SizedBox(height: 2),
                    Text('${ayahCount(s.ayahs.length)} · ${dl ? 'محفوظة على الجهاز' : 'أون لاين'}',
                        textAlign: TextAlign.right, style: TextStyle(color: t.muted, fontSize: 12)),
                  ],
                ),
              ),
            ),
            GestureDetector(
              onTap: () => _toggleFav(s.n),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: AppIcon('star', size: 17, color: _favs.contains(s.n) ? t.gold : t.muted),
              ),
            ),
            if (p != null)
              Row(
                children: [
                  GestureDetector(
                    onTap: () => setState(() => _busy.remove(s.n)),
                    child: AppIcon('close', size: 13, color: t.text),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 42,
                    child: Column(
                      children: [
                        Text('${ar((p * 100).round())}%', style: TextStyle(color: t.muted, fontSize: 10)),
                        const SizedBox(height: 2),
                        TideBar(progress: p, height: 3, color: t.gold, trackColor: t.glassBorder),
                      ],
                    ),
                  ),
                ],
              )
            else if (dl)
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.primary.withValues(alpha: 0.2),
                ),
                child: AppIcon('check', size: 15, color: t.primary),
              )
            else
              GestureDetector(
                onTap: () => _save(s.n),
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: AppIcon('download', size: 17, color: t.gold),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _playerBar(AppTheme t, Surah s) {
    final dur = _dur.inMilliseconds;
    final pct = dur > 0 ? (_pos.inMilliseconds / dur).clamp(0.0, 1.0) : 0.0;
    return Positioned(
      left: 16,
      right: 16,
      bottom: 96,
      child: Glass(
        t: t,
        strong: true,
        color: t.surface,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${plainName(s.name)} · ${_recName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              fontFamily: 'UI',
                              color: t.text,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(_downloaded.contains(s.n) ? 'محفوظة على الجهاز · تشتغل بدون نت' : 'بتشتغل أون لاين',
                          textAlign: TextAlign.right, style: TextStyle(color: t.muted, fontSize: 11.5)),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => _videoSheet(s),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: AppIcon('download', size: 16, color: t.gold),
                  ),
                ),
                GestureDetector(
                  onTap: _stop,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AppIcon('close', size: 15, color: t.muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(_fmt(_pos), style: TextStyle(color: t.muted, fontSize: 11, fontFeatures: const [FontFeature.tabularFigures()])),
                const SizedBox(width: 8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, box) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) {
                        if (box.maxWidth <= 0) return;
                        _seekFraction(d.localPosition.dx / box.maxWidth);
                      },
                      child: SizedBox(
                        height: 22,
                        width: double.infinity,
                        child: Center(
                          child: SizedBox(
                            width: double.infinity,
                            child: TideBar(progress: pct, height: 5, color: t.gold, trackColor: t.glassBorder),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(_fmt(_dur), style: TextStyle(color: t.muted, fontSize: 11, fontFeatures: const [FontFeature.tabularFigures()])),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _prev,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(child: AppIcon('chevR', size: 20, color: t.text)),
                  ),
                ),
                const SizedBox(width: 24),
                GestureDetector(
                  onTap: _toggle,
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.primary.withValues(alpha: 0.3),
                      border: Border.all(color: t.primary.withValues(alpha: 0.55)),
                    ),
                    child: Center(
                      child: _playing
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(width: 4, height: 16, color: t.text),
                                const SizedBox(width: 4),
                                Container(width: 4, height: 16, color: t.text),
                              ],
                            )
                          : Padding(
                              padding: const EdgeInsets.only(left: 3),
                              child: Icon(Icons.play_arrow_rounded, size: 30, color: t.text),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _next,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(child: AppIcon('chevL', size: 20, color: t.text)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickReciter(AppTheme t) async {
    final id = await showReciterPicker(context, t, _reciter);
    if (id != null && mounted) _setReciter(id);
  }
}
