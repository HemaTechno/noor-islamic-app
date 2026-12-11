import 'dart:async';
import 'dart:ui' show ImageFilter;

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
import '../reciter_photos.dart';
import '../quran_full.dart';
import '../theme.dart';
import '../util.dart';
import '../voice_nav.dart';
import '../voice_sheet.dart';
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
      // حالة تجريبية واضحة للحساب: دقيقة من أربع دقايق = ربع الشريط بالظبط.
      _dur = const Duration(seconds: 240);
      _pos = const Duration(seconds: 60);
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
      if (mounted) {
        setState(() {
          _pos = v;
          // The length can arrive after the first ticks; take it the moment it does, so the
          // bar and the step buttons stop being dead weight.
          if (_dur <= Duration.zero) {
            final d = p.duration;
            if (d != null && d > Duration.zero) _dur = d;
          }
        });
      }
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

  /// «شغّل سورة الكهف» أو «سورة يس للحصري»: المايك بيسمع على الجهاز وبيشغّل السورة،
  /// وبيغيّر القارئ لو اسمه اتقال.
  Future<void> _voice() async {
    HapticFeedback.selectionClick();
    final p = await askVoice<PlayTarget>(
      context,
      t: widget.t,
      parse: parsePlayCommand,
      hint: 'شغّل سورة الكهف · سورة يس للحصري',
    );
    if (p == null || !mounted) return;
    if (p.reciterId != null && p.reciterId != _reciter) _setReciter(p.reciterId!);
    _toast(p.label);
    await _play(p.surah);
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
        // playAll has already opened the file, so the player knows the length by now. Zeroing
        // it here left the bar with no length at all: the two step buttons and the seek bar
        // both bail out when the length is unknown, which is what made them look dead.
        _dur = _player?.duration ?? Duration.zero;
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

  /// النسبة اللي الصباع واقف عليها وهو بيسحب، أو null لو مش بيسحب. الشريط بيتحرك معاه على
  /// طول، والصوت بينط للسكة الجديدة لما يسيب، عشان السحب ما يبقاش تقطيع في التلاوة.
  double? _dragPct;

  void _seekFraction(double f) {
    var d = _dur.inMilliseconds;
    if (d <= 0) {
      final live = _player?.duration;
      if (live != null && live > Duration.zero) {
        d = live.inMilliseconds;
        setState(() => _dur = live);
      }
    }
    if (d <= 0) return;
    final ms = (d * f.clamp(0.0, 1.0)).round();
    setState(() => _pos = Duration(milliseconds: ms));
    _player?.seek(Duration(milliseconds: ms));
    _pushWidget(force: true);
  }

  /// زرار «±١٠»: خطوة ثابتة من مكان الوقوف الحالي، وبتتقص عند أول السورة وآخرها.
  void _step(int seconds) {
    HapticFeedback.selectionClick();
    // The length is not required: a relative step works on the player's own position, and the
    // player clamps it at the ends. Requiring the length here is what left the buttons doing
    // nothing whenever it had not arrived yet.
    final from = _player?.position ?? _pos;
    final d = _dur.inMilliseconds;
    var ms = from.inMilliseconds + seconds * 1000;
    if (ms < 0) ms = 0;
    if (d > 0 && ms > d) ms = d;
    setState(() => _pos = Duration(milliseconds: ms));
    _player?.seekBy(Duration(seconds: seconds));
    _pushWidget(force: true);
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
      reciterId: _reciter,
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
          padding: EdgeInsets.fromLTRB(16, topPad(context) + ds.bar + 30, 16, _cur > 0 ? ds.bar + 108 : ds.bar + 24),
          children: [
            Glass(
              t: t,
              strong: true,
              padding: EdgeInsets.zero,
              // صورة الشيخ جوه الكارت نفسه: زجاج شفاف تحت الكلام، مش صورة جنبه. باهتة وعلى
              // الجناب عشان اسم السورة والقارئ يفضلوا مقروئين فوقها.
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: Stack(
                  children: [
                    // التصميم اللي اختاره: الصورة مالية الكارت ومموّهة، والنص فوقها.
                    // البلور على الصورة نفسها (مش أصل جديد) فمفيش زيادة في حجم الـAPK.
                    if (reciterPhoto(_reciter) != null)
                      Positioned.fill(
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(sigmaX: 4.5, sigmaY: 4.5),
                          child: Image.asset(
                            reciterPhoto(_reciter)!,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                          ),
                        ),
                      ),
                    if (reciterPhoto(_reciter) != null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  t.bgBottom.withValues(alpha: 0.10),
                                  t.bgBottom.withValues(alpha: 0.72),
                                  t.bgBottom.withValues(alpha: 0.94),
                                ],
                                stops: const [0.0, 0.55, 0.92],
                              ),
                            ),
                          ),
                        ),
                      ),
                    Padding(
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
                  Row(
                    children: [
                      // الزرار الأول في RTL = أقصى اليمين، بعيد عن صورة الشيخ اللي على الشمال.
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _voice,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: t.gold.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: t.gold.withValues(alpha: 0.45)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon('mic', size: 14, color: t.gold),
                              const SizedBox(width: 5),
                              Text('قول',
                                  style: TextStyle(
                                      color: t.gold,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(_recName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(color: t.gold, fontSize: 13.5)),
                      ),
                    ],
                  ),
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
                  ],
                ),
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

  // شريط المشغل: رفيع وملزوق فوق الدوك، بصورة القارئ وبانر وراه وشريط تقدم بيتسحب
  // والوقت المعدّي والكلي مكتوبين موجبين.
  Widget _playerBar(AppTheme t, Surah s) {
    final dur = _dur.inMilliseconds;
    final live = dur > 0 ? (_pos.inMilliseconds / dur).clamp(0.0, 1.0) : 0.0;
    final pct = _dragPct ?? live;
    final shownPos = _dragPct != null && dur > 0
        ? Duration(milliseconds: (dur * _dragPct!).round())
        : _pos;
    final photo = reciterPhoto(_reciter);
    return Positioned(
      left: 0,
      right: 0,
      bottom: ds.bar,
      // زجاج: الحرف اللي فوق شفاف واللي وراه بيتضبّب، واللون بيتمم لتحت عشان الكلام
      // يفضل مقروء. الضباب هو اللي بيمنع السور اللي بتعدي وراه إنها تتخانق مع العنوان.
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // The very top edge is the glass: thin, light, and blurred behind. It goes
                // solid by the middle of the bar, so the surah's name and the times are
                // always on a solid colour and never fight the list sliding under them.
                colors: [
                  t.tabBg.withValues(alpha: 0.30),
                  t.tabBg.withValues(alpha: 0.72),
                  t.tabBg.withValues(alpha: 0.96),
                  t.tabBg,
                ],
                stops: const [0, 0.12, 0.26, 1],
              ),
              border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.18))),
              // نفس صورة القارئ اللي في الكارت، معتّمة ورا الشريط. الشريط رفيع (~٩٠px)
              // فالبلور مش هيبان فيه، والمعالجة اللي بتقرا هي نفس الصورة بنفس مكانها.
              image: photo == null
                  ? null
                  : DecorationImage(
                      image: AssetImage(photo),
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      opacity: 0.34,
                      colorFilter: ColorFilter.mode(
                        t.tabBg.withValues(alpha: 0.45),
                        BlendMode.srcOver,
                      ),
                    ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 19, 12, 7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                // صورة الشيخ في دايرة؛ اللي مفيش له صورة بياخد علامة التطبيق.
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: t.gold.withValues(alpha: 0.5)),
                    color: t.glass,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: photo == null
                      ? _avatarFallback(t)
                      : Image.asset(photo,
                          fit: BoxFit.cover,
                          // الأيقونة بتفضل مكانها لحد ما الصورة تتحمّل، عشان الدايرة ما تبقاش فاضية.
                          frameBuilder: (ctx, child, frame, sync) =>
                              frame == null ? _avatarFallback(t) : child,
                          errorBuilder: (_, __, ___) => _avatarFallback(t)),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${plainName(s.name)} · ${_recName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              fontFamily: 'UI',
                              color: t.text,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600)),
                      Text(_downloaded.contains(s.n) ? 'محفوظة · بدون نت' : 'أون لاين',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontFamily: 'UI', color: t.muted, fontSize: 9.5)),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                _barTap('chevR', 17, t.text, _prev),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _toggle,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.gold,
                      boxShadow: [
                        BoxShadow(
                            color: t.gold.withValues(alpha: 0.28),
                            blurRadius: 8,
                            spreadRadius: 1),
                      ],
                    ),
                    child: Center(
                      child: AppIcon(_playing ? 'pause' : 'play', size: 16, color: t.bgTop),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _barTap('chevL', 17, t.text, _next),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                // المعدّي عند بداية التعبئة (يمين في RTL) وبالذهبي، والكلي على الطرف التاني.
                // وفي النص: زرار «−١٠» ورا الشريط، و«+١٠» قبله، وشريط بيتسحب بالإيد.
                SizedBox(
                  width: 40,
                  child: Text(_fmt(shownPos),
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontFamily: 'UI',
                          color: t.gold,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ),
                _stepPill(t, '−١٠', () => _step(-10)),
                const SizedBox(width: 5),
                Expanded(child: _seekBar(t, pct)),
                const SizedBox(width: 5),
                _stepPill(t, '+١٠', () => _step(10)),
                SizedBox(
                  width: 40,
                  child: Text(_fmt(_dur),
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontFamily: 'UI',
                          color: t.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              ],
            ),
          ],
            ),
          ),
        ),
      ),
    );
  }

  /// شريط تقدم بيتسحب: مقبض واضح، والضغط أو السحب بينقل على طول. في RTL الشريط
  /// بيتعمر من اليمين للشمال، فالنسبة بتتحسب من اليمين.
  Widget _seekBar(AppTheme t, double pct) {
    return LayoutBuilder(
      builder: (ctx, box) {
        double frac(Offset local) =>
            box.maxWidth <= 0 ? 0 : 1 - (local.dx / box.maxWidth).clamp(0.0, 1.0);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            HapticFeedback.selectionClick();
            _seekFraction(frac(d.localPosition));
          },
          onHorizontalDragStart: (d) => setState(() => _dragPct = frac(d.localPosition)),
          onHorizontalDragUpdate: (d) => setState(() => _dragPct = frac(d.localPosition)),
          onHorizontalDragEnd: (_) {
            final f = _dragPct;
            setState(() => _dragPct = null);
            if (f != null) _seekFraction(f);
          },
          onHorizontalDragCancel: () => setState(() => _dragPct = null),
          child: SizedBox(
            height: 30,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: Center(
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: t.text.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: pct.clamp(0.0, 1.0),
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: t.gold,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment(1 - 2 * pct.clamp(0.0, 1.0), 0),
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.gold,
                      border: Border.all(color: t.tabBg, width: 2),
                      boxShadow: [
                        BoxShadow(
                            color: t.gold.withValues(alpha: 0.35),
                            blurRadius: 6,
                            spreadRadius: 1),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// زرار خطوة صغيرة: «−١٠» و«+١٠» ثانية جنب الشريط.
  Widget _stepPill(AppTheme t, String label, VoidCallback onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 28,
          // حشو أوسع: الإيد على الشاشة مش بالمليمتر، والزرار ٢٨ في ٢٨ بيتصاب.
          padding: const EdgeInsets.symmetric(horizontal: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: t.glass,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.gold.withValues(alpha: 0.45)),
          ),
          child: Text(label,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                  fontFamily: 'UI',
                  color: t.gold,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700)),
        ),
      );

  /// بديل صورة الشيخ: علامة واضحة، مش دايرة فاضية.
  Widget _avatarFallback(AppTheme t) =>
      Center(child: AppIcon('user', size: 17, color: t.gold));

  Widget _barTap(String icon, double size, Color color, VoidCallback onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
            width: 30, height: 30, child: Center(child: AppIcon(icon, size: size, color: color))),
      );

  Future<void> _pickReciter(AppTheme t) async {
    final id = await showReciterPicker(context, t, _reciter);
    if (id != null && mounted) _setReciter(id);
  }
}
