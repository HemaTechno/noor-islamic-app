import 'dart:async';
import 'dart:convert';

import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../ayah_audio.dart';
import '../ayah_hit.dart';
import '../ayah_menu.dart';
import '../ayah_sheet.dart';
import '../motion.dart';
import '../mushaf_lines.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../loading.dart';
import '../icons.dart';
import '../quran_full.dart';
import '../quran_audio.dart';
import '../reciter_picker.dart';
import '../theme.dart';
import '../util.dart';
import '../voice.dart';
import '../voice_nav.dart';
import '../widgets.dart';
import 'quran_audio_view.dart';
import 'wird.dart';

const _tabs = <({String id, String label, String icon})>[
  (id: 'mushaf', label: 'المصحف', icon: 'book'),
  (id: 'list', label: 'السور', icon: 'list'),
  (id: 'wird', label: 'الورد اليومي', icon: 'flame'),
  (id: 'audio', label: 'تلاوة', icon: 'volume'),
];

/// القرآن — المصحف صفحة صفحة، وقايمة السور.
class QuranTab extends StatefulWidget {
  final AppTheme t;

  /// Told when the reader takes the whole screen and when it hands it back, so the shell
  /// can drop the dock and the status bar while he is reading.
  final ValueChanged<bool>? onImmersive;
  const QuranTab({super.key, required this.t, this.onImmersive});

  @override
  State<QuranTab> createState() => _QuranTabState();
}

class _QuranTabState extends State<QuranTab> {
  String _mode = 'mushaf';
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // The mushaf is where this tab opens, and it opens full screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _ready && _mode == 'mushaf') widget.onImmersive?.call(true);
    });
    Quran.load().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      if (_mode == 'mushaf') widget.onImmersive?.call(true);
    }).catchError((Object e) {
      if (mounted) setState(() => _error = '$e');
    });
  }

  /// The reader's back button, and Android's back: both leave the page for the surah
  /// index, which is the door to the rest of the Quran's views.
  void _leaveReader() {
    setState(() => _mode = 'list');
    widget.onImmersive?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('مش قادر يفتح نص القرآن على الجهاز ده.\n$_error',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.muted, fontSize: 13, height: 1.7)),
        ),
      );
    }
    if (!_ready) return BaseeraLoading(t: t, label: 'بفتح المصحف…');
    return PopScope(
      canPop: _mode != 'mushaf',
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _mode != 'mushaf') return;
        _leaveReader();
      },
      child: Stack(
      children: [
        Positioned.fill(
          child: _mode == 'list'
              ? SurahList(t: t)
              : _mode == 'wird'
                  ? WirdView(t: t)
                  : _mode == 'audio'
                      ? QuranAudioView(t: t)
                      : Mushaf(
                          t: t,
                          fullscreen: true,
                          onExit: _leaveReader,
                        ),
        ),
        // Nothing but the page while he reads: the way between the Quran's own views is
        // the back button, and the dock comes back with it.
        if (_mode != 'mushaf')
          Sidebar(
            items: _tabs,
            value: _mode,
            onChange: (v) {
              setState(() => _mode = v);
              widget.onImmersive?.call(false);
            },
            t: t,
          ),
      ],
      ),
    );
  }
}

/// What he saved: the ayahs he marked in the surah view. The old single `quran-mark` is
/// folded into the list the first time it is read, so nothing he saved earlier is lost.
Future<List<({int n, int a})>> savedAyahs() async {
  final p = await SharedPreferences.getInstance();
  final out = <({int n, int a})>[];
  final raw = p.getString('quran-marks');
  if (raw != null) {
    try {
      for (final e in (jsonDecode(raw) as List)) {
        final m = e as Map<String, dynamic>;
        out.add((n: m['n'] as int, a: m['a'] as int));
      }
    } catch (_) {}
  } else {
    final one = p.getString('quran-mark');
    if (one != null) {
      try {
        final m = jsonDecode(one) as Map<String, dynamic>;
        out.add((n: m['n'] as int, a: m['a'] as int));
        await saveAyahs(out);
      } catch (_) {}
    }
  }
  return out;
}

Future<void> saveAyahs(List<({int n, int a})> list) async {
  final p = await SharedPreferences.getInstance();
  await p.setString(
      'quran-marks', jsonEncode([for (final m in list) {'n': m.n, 'a': m.a}]));
}

// ── المصحف ──────────────────────────────────────────────────────────────────
class Mushaf extends StatefulWidget {
  final AppTheme t;

  /// Where to open when nothing is saved yet (the saved page still wins). Used by the
  /// screenshot tests so a page can be rendered without tapping through the mushaf.
  final int? startPage;

  /// Reading mode: no dock, no status bar, no side rail — the page and a way out.
  final bool fullscreen;

  /// Called by the reader's back button.
  final VoidCallback? onExit;
  const Mushaf({super.key, required this.t, this.startPage, this.fullscreen = false, this.onExit});

  @override
  State<Mushaf> createState() => _MushafState();
}

class _MushafState extends State<Mushaf> {
  late final PageController _pc;
  int _page = 1;
  double _size = 26;
  int? _mark;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _pc = PageController(initialPage: 0);
    _boot();
  }

  Future<void> _boot() async {
    final prefs = await SharedPreferences.getInstance();
    final p = prefs.getInt('mushaf-page') ?? widget.startPage ?? 1;
    final s = prefs.getDouble('mushaf-size') ?? 26;
    final m = prefs.getInt('mushaf-bookmark');
    if (!mounted) return;
    setState(() {
      _page = p.clamp(1, 604);
      _size = s.clamp(18, 40);
      _mark = m == null ? null : m.clamp(1, 604);
      _loaded = true;
    });
    // jump after the first frame, once the controller has clients
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pc.hasClients) _pc.jumpToPage(_page - 1);
    });
  }

  /// «قول سورة الكهف»: المايك بيسمع على الجهاز، وبنروح للصفحة اللي الكلام معناه.
  Future<void> _voice() async {
    HapticFeedback.selectionClick();
    final target = await showModalBottomSheet<VoiceTarget>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _VoiceSheet(t: widget.t),
    );
    if (target == null || !mounted) return;
    _go(target.page);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(target.label),
      behavior: SnackBarBehavior.floating,
      backgroundColor: widget.t.tabBg,
      duration: const Duration(seconds: 3),
    ));
  }

  void _go(int p) {
    final n = p.clamp(1, 604);
    if (!_pc.hasClients) return;
    if (reduceMotion(context)) {
      _pc.jumpToPage(n - 1);
      return;
    }
    _pc.animateToPage(n - 1,
        duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  /// One page at a time: tapping again on the marked page clears it.
  Future<void> _toggleMark() async {
    HapticFeedback.mediumImpact();
    final next = _mark == _page ? null : _page;
    setState(() => _mark = next);
    final p = await SharedPreferences.getInstance();
    if (next == null) {
      await p.remove('mushaf-bookmark');
    } else {
      await p.setInt('mushaf-bookmark', next);
    }
  }

  void _resize(double d) {
    HapticFeedback.selectionClick();
    final n = (_size + d).clamp(18.0, 40.0);
    setState(() => _size = n);
    SharedPreferences.getInstance().then((p) => p.setDouble('mushaf-size', n));
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    if (!_loaded) return const SizedBox();
    return Column(
      children: [
        if (widget.fullscreen)
          _readerTop(t)
        else
          SizedBox(height: topPad(context) + ds.bar + 26),
        Expanded(
          child: PageView.builder(
            controller: _pc,
            itemCount: 604,
            reverse: true,
            onPageChanged: (i) {
              final n = i + 1;
              setState(() => _page = n);
              SharedPreferences.getInstance().then((p) => p.setInt('mushaf-page', n));
            },
            itemBuilder: (_, i) =>
                _MushafPage(page: i + 1, size: _size, t: t, marked: _mark == i + 1),
          ),
        ),
        _controls(t, bottom: widget.fullscreen ? 12 + MediaQuery.of(context).padding.bottom : 100),
      ],
    );
  }

  /// The reader's own header: one clear way out, and nothing else competing with the page.
  Widget _readerTop(AppTheme t) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 8 + MediaQuery.of(context).padding.top, 12, 2),
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              widget.onExit?.call();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: t.tabBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: t.glassBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon('chevR', size: 16, color: t.text),
                  const SizedBox(width: 6),
                  Text('رجوع',
                      style: TextStyle(
                          color: t.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          const Spacer(),
          Text(
            _mark == _page ? 'محفوظة' : '',
            style: TextStyle(color: t.gold, fontSize: 12),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _voice,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: t.tabBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: t.glassBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon('mic', size: 16, color: t.gold),
                  const SizedBox(width: 6),
                  Text('قول',
                      style: TextStyle(
                          color: t.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls(AppTheme t, {double bottom = 100}) {
    Widget btn(String icon, VoidCallback tap, {double size = 18}) => GestureDetector(
          onTap: tap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: t.tabBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: t.glassBorder),
            ),
            child: AppIcon(icon, size: size, color: t.text),
          ),
        );

    return Padding(
      padding: EdgeInsets.fromLTRB(14, 6, 14, bottom),
      child: Row(
        children: [
          btn('menu', () => _openIndex(t)),
          const SizedBox(width: 8),
          btn('bookmark', () => _openSaved(t)),
          btn('plus', () => _resize(2)),
          const SizedBox(width: 8),
          btn('minus', () => _resize(-2)),
          const Spacer(),
          btn('chevR', () => _go(_page - 1)),
          // Shrinks instead of overflowing: the counter is the only part of this row whose
          // width depends on how many digits the page number has.
          Flexible(
            child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(ar('$_page'),
                      style: TextStyle(
                          color: t.text,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                  Text(' / ${ar('${Quran.pages.isEmpty ? mushafPages : Quran.pages.length - 1}')}',
                      style: TextStyle(
                          color: t.muted,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ],
              ),
            ),
            ),
            ),
          ),
          btn('chevL', () => _go(_page + 1)),
        ],
      ),
    );
  }

  /// «المحفوظات»: the page he marked, where he last stopped, and every ayah he saved.
  Future<void> _openSaved(AppTheme t) async {
    HapticFeedback.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    var marks = await savedAyahs();
    int? page = prefs.getInt('mushaf-bookmark');
    final last = prefs.getInt('mushaf-page') ?? _page;
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.bgMid,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(builder: (c, setSheet) {
          Widget row(String label, String value,
                  {VoidCallback? onTap, Future<void> Function()? onDelete}) =>
              InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  child: Row(
                    children: [
                      Expanded(
                          child: Text(label,
                              style: TextStyle(color: t.text, fontSize: 15),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis)),
                      if (value.isNotEmpty)
                        Text(value, style: TextStyle(color: t.gold, fontSize: 14)),
                      if (onDelete != null) ...[
                        const SizedBox(width: 14),
                        GestureDetector(
                          onTap: onDelete,
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: AppIcon('close', size: 15, color: t.muted),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.6),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
                    child: Text('المحفوظات',
                        style: TextStyle(
                            color: t.text, fontSize: 19, fontWeight: FontWeight.w600)),
                  ),
                  row(_mark == _page ? 'شيل حفظ الصفحة دي' : 'احفظ الصفحة دي', '',
                      onTap: () async {
                    await _toggleMark();
                    final p = await SharedPreferences.getInstance();
                    setSheet(() => page = p.getInt('mushaf-bookmark'));
                    if (mounted) setState(() {});
                  }),
                  if (page != null)
                    row('الصفحة المحفوظة', ar('$page'), onTap: () {
                      Navigator.pop(c);
                      _go(page!);
                    }, onDelete: () async {
                      final p = await SharedPreferences.getInstance();
                      await p.remove('mushaf-bookmark');
                      setSheet(() => page = null);
                      if (mounted) setState(() => _mark = null);
                    }),
                  row('آخر قراءة', ar('$last'), onTap: () {
                    Navigator.pop(c);
                    _go(last);
                  }),
                  if (marks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                      child: Text('لسه محفظتش آية. اضغط مطوّل على أي آية في تبويب السور.',
                          style: TextStyle(color: t.muted, fontSize: 13)),
                    )
                  else
                    for (final m in List.of(marks))
                      row(
                        '${Quran.surahs[m.n - 1].shortName} · آية ${ar('${m.a + 1}')}',
                        '',
                        onTap: () {
                          Navigator.pop(c);
                          final s = Quran.surahs[m.n - 1];
                          _go(m.a < s.pages.length ? s.pages[m.a] : 1);
                        },
                        onDelete: () async {
                          marks = List.of(marks)..remove(m);
                          await saveAyahs(marks);
                          setSheet(() {});
                          if (mounted) setState(() {});
                        },
                      ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  void _openIndex(AppTheme t) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.bgMid,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          height: MediaQuery.of(c).size.height * 0.8,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('اختر سورة',
                    style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w600)),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: Quran.surahs.length,
                  separatorBuilder: (_, __) =>
                      Container(height: 1, color: t.glassBorder.withValues(alpha: 0.5)),
                  itemBuilder: (_, i) {
                    final s = Quran.surahs[i];
                    return InkWell(
                      onTap: () {
                        Navigator.pop(c);
                        _go(Quran.firstPage[s.n] ?? 1);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            Text(ar('${s.n}. ${s.shortName}'),
                                style: TextStyle(color: t.text, fontSize: 17)),
                            const Spacer(),
                            Text(ar('${Quran.firstPage[s.n] ?? 1}'),
                                style: TextStyle(color: t.muted, fontSize: 14)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MushafPage extends StatefulWidget {
  final int page;
  final double size;
  final AppTheme t;
  final bool marked;
  const _MushafPage(
      {required this.page, required this.size, required this.t, this.marked = false});

  @override
  State<_MushafPage> createState() => _MushafPageState();
}

/// One ayah's place inside a block of spans: the offsets are what the selection menu
/// needs to know which ayah was pressed and where it sits on the screen.
typedef _AyahRange = ({int surah, int ayah, int start, int end, String text, String surahName});

/// Leading of one printed line, as a multiple of the type size: the ratio the page is laid
/// out with, used for the line box and for working out how large the type can be.
const double _lineHeight = 1.3;
const double _lineBox = 1.55;

class _MushafPageState extends State<_MushafPage> {
  /// The band skin of this page, taken from the theme so it switches on its own: the light
  /// theme keeps the deep teal band, and every dark theme gets the band from its own colour.
  Color get _bandColor => widget.t.light
      ? const Color(0xFF0F4C48)
      : Color.lerp(widget.t.primary, const Color(0xFF04070A), 0.62)!;
  Color get _paperColor => widget.t.light
      ? const Color(0xFFFBF7EC)
      : Color.lerp(widget.t.bgBottom, const Color(0xFFEFE3C6), 0.22)!;
  Color get _inkColor => widget.t.light
      ? const Color(0xFF16302C)
      : Color.lerp(widget.t.text, const Color(0xFFF3E9D2), 0.45)!;
  Color get _copperColor => widget.t.light ? const Color(0xFFB4703A) : widget.t.gold;
  Color get _onBandColor => widget.t.light ? const Color(0xFFFBF7EC) : const Color(0xFFF6EFDD);

  final _keys = <GlobalKey>[];
  final _ranges = <List<_AyahRange>>[];
  String _reciter = reciters.first.id;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((sp) {
      final r = sp.getString('quran-reciter');
      if (mounted && r != null && reciters.any((x) => x.id == r)) setState(() => _reciter = r);
    }).catchError((_) {});
  }

  /// The page as the print sets it: fifteen lines, each already broken where the press
  /// breaks it, the surah band and the basmala in their own line slots.
  Widget _sheet(BoxConstraints box, Color ink, AppTheme t) {
    final rows = MushafLines.of(widget.page);
    if (rows.isEmpty) return const SizedBox.shrink();
    final width = box.maxWidth;
    final base = widget.size;
    // One size for the whole page: the longest line has to fit, so every line shares a
    // single size and a single leading, the way a printed page does.
    var widest = 0.0;
    for (final l in rows) {
      if (!l.isText) continue;
      final w = _measure(l.plain, base);
      if (w > widest) widest = w;
    }
    // One size for the whole page, chosen so the longest line reaches the page edges: the
    // press sets every line at the same size and the shorter lines fall short of the edge,
    // they are not blown up to fill it.
    final rowH = box.maxHeight / rows.length;
    // The type is set as large as the page allows on both axes: the longest line has to reach
    // the paper edge, and the fifteen lines still have to sit inside the frame without the
    // last one falling out of it.
    final fsW = widest > 0 ? base * width / widest : base;
    final fsH = rowH / _lineBox;
    // The fit: the size that makes the longest line reach the paper edge. It is the same
    // whatever the reader set, because both terms carry the font size already.
    final fit = fsW < fsH ? fsW : fsH;
    // The reader's size is a zoom on the printed page, not a second font size. The page is
    // always set the way the press sets it — fifteen lines, each broken where the press breaks
    // it — and then the whole sheet is scaled. Sizing the type directly re-broke every line at
    // a width the press never used, so the words ran past the paper and the harakat of one
    // line sat on the next.
    final fs = fit;
    final zoom = (base / 26).clamp(0.7, 1.9);
    _keys.clear();
    _ranges.clear();
    final children = <Widget>[];
    for (final l in rows) {
      final bi = children.length;
      _keys.add(GlobalKey());
      _ranges.add(<_AyahRange>[]);
      if (l.t == 'h') {
        children.add(_band(l.x, t));
      } else if (l.t == 'b') {
        children.add(SizedBox(
          height: fs * _lineBox,
          child: Center(
            child: Text(basmala,
                maxLines: 1,
                style: TextStyle(
                    fontFamily: 'AmiriQuran', color: ink, fontSize: fs * 0.92, height: 1.15)),
          ),
        ));
      } else {
        children.add(_line(l, bi, fs, ink, t));
      }
    }
    // The printed page has fifteen lines and the page is exactly as tall as they are: every
    // line takes an equal share of the height, so a page that runs short still fills the paper
    // instead of leaving a hole under the last line.
    final sheet = Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in children)
          SizedBox(height: rowH, child: Center(widthFactor: 1, child: c)),
      ],
    );
    if ((zoom - 1).abs() < 0.02) return sheet;
    final scaled = FittedBox(
      fit: BoxFit.fill,
      alignment: Alignment.topCenter,
      child: SizedBox(width: width, height: box.maxHeight, child: sheet),
    );
    if (zoom < 1) {
      return Center(
        child: SizedBox(width: width * zoom, height: box.maxHeight * zoom, child: scaled),
      );
    }
    // Bigger than the paper: the page keeps its shape and the reader pans it, the way a
    // magnified page moves under the hand.
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        child: SizedBox(width: width * zoom, height: box.maxHeight * zoom, child: scaled),
      ),
    );
  }

  double _measure(String s, double fs) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(fontFamily: 'AmiriQuran', fontSize: fs, height: 1.2)),
      textDirection: TextDirection.rtl,
      maxLines: 1,
    )..layout();
    final w = tp.width;
    tp.dispose();
    return w;
  }

  String _surahName(int n) =>
      n >= 1 && n <= Quran.surahs.length ? Quran.surahs[n - 1].shortName : '';

  /// The surah's own band, on the paper. It has to be copper on the paper, not the band's
  /// green: the strip at the top of the page is the green one, and this one sits on paper, so
  /// a green title here came out as an empty pill and a surah that starts in the middle of a
  /// page had no name at all.
  Widget _band(String title, AppTheme t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 12),
          decoration: BoxDecoration(
            color: _copperColor.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: _copperColor.withValues(alpha: 0.55)),
          ),
          child: Text(title,
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                  fontFamily: 'Amiri',
                  fontWeight: FontWeight.w700,
                  color: _copperColor,
                  fontSize: 16)),
        ),
      );

  /// The ayah number as the printed page draws it: a filled medallion with the number inside.
  Widget _medallion(int n, double fs, AppTheme t) => Container(
        width: fs * 0.88,
        height: fs * 0.88,
        margin: EdgeInsets.symmetric(horizontal: fs * 0.09),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.t.light
              ? _bandColor.withValues(alpha: 0.08)
              : _copperColor.withValues(alpha: 0.16),
          border: Border.all(
              color: widget.t.light
                  ? _bandColor.withValues(alpha: 0.75)
                  : _copperColor.withValues(alpha: 0.95),
              width: widget.t.light ? 0.9 : 1.0),
        ),
        child: Text(ar('$n'),
            style: TextStyle(
                fontFamily: 'UI',
                fontSize: fs * 0.42,
                height: 1,
                fontWeight: FontWeight.w600,
                color: widget.t.light ? _bandColor : const Color(0xFFF8F0DC))),
      );

  Widget _line(MushafLine l, int bi, double fs, Color ink, AppTheme t) {
    final spans = <InlineSpan>[];
    final rs = <_AyahRange>[];
    var off = 0;
    for (final f in l.f) {
      if (f.text == null) {
        spans.add(WidgetSpan(
            alignment: PlaceholderAlignment.middle, child: _medallion(f.ayah, fs, t)));
        off += 1;
        continue;
      }
      final body = f.text!;
      spans.add(TextSpan(text: '$body '));
      rs.add((
        surah: f.surah,
        ayah: f.ayah - 1,
        start: off,
        end: off + body.length + 1,
        text: body,
        surahName: _surahName(f.surah),
      ));
      off += body.length + 1;
    }
    _ranges[bi] = rs;
    return SizedBox(
      height: fs * _lineBox,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _prefetch(_ranges, bi, d.globalPosition),
        onTapUp: (d) => _select(_ranges, bi, d.globalPosition),
        onLongPressStart: (d) => _select(_ranges, bi, d.globalPosition),
        child: Text.rich(
          TextSpan(children: spans),
          key: _keys[bi],
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          maxLines: 1,
          style: TextStyle(fontFamily: 'AmiriQuran', color: ink, fontSize: fs, height: _lineHeight),
        ),
      ),
    );
  }

  /// The ayah under the finger, found from the boxes the text was actually painted in.
  ///
  /// The first version used the character offset the paragraph reports, which put the box on
  /// the neighbour whenever the finger landed on a boundary, on the ayah rosette, or in the
  /// margin — the box looked wrong because it was on the wrong ayah. A box hit test cannot
  /// pick a neighbour: the finger has to be inside that ayah's own painted line.
  ({_AyahRange r, Rect rect, double lineH})? _hitAyah(
      RenderParagraph ro, List<_AyahRange> list, Offset local) {
    final boxes = <List<Rect>>[];
    for (final r in list) {
      boxes.add(ro
          .getBoxesForSelection(
            TextSelection(baseOffset: r.start, extentOffset: r.end),
            boxHeightStyle: BoxHeightStyle.max,
          )
          .map((b) => Rect.fromLTRB(b.left, b.top, b.right, b.bottom))
          .toList());
    }
    final found = pickAyahAt(boxes, local);
    if (found == null) return null;
    return (r: list[found.index], rect: found.rect, lineH: found.lineH);
  }

  /// The floating menu: read the ayah aloud, or open its tafsir.
  Future<void> _select(List<List<_AyahRange>> ranges, int bi, Offset global) async {
    if (bi >= _keys.length) return;
    final ctx = _keys[bi].currentContext;
    if (ctx == null) return;
    final ro = ctx.findRenderObject();
    if (ro is! RenderParagraph) return;
    final list = ranges[bi];
    if (list.isEmpty) return;
    final found = _hitAyah(ro, list, ro.globalToLocal(global));
    if (found == null) return;
    final hit = found.r;
    final rect = found.rect;
    final lineH = found.lineH;
    final origin = ro.localToGlobal(rect.topLeft);
    final anchor = Rect.fromLTWH(origin.dx, origin.dy, rect.width, rect.height);

    await showAyahMenu(
      context: context,
      t: widget.t,
      anchor: anchor,
      label: 'آية ${ar('${hit.ayah + 1}')}',
      readLabel: 'اقرأها',
      tafsirLabel: 'تفسير',
      reciterName: reciters.firstWhere((r) => r.id == _reciter, orElse: () => reciters.first).name,
      onPickReciter: _pickVoice,
      gap: lineH - 7,
      onRead: () => _read(hit.surah, hit.ayah + 1),
      onTafsir: () => showAyahTafsir(
        context: context,
        t: widget.t,
        surah: hit.surah,
        ayah: hit.ayah + 1,
        surahName: hit.surahName,
        ayahText: hit.text,
      ),
      helpLabel: 'شرح',
      onHelp: () => showAyahHelp(
        context: context,
        t: widget.t,
        surah: hit.surah,
        ayah: hit.ayah + 1,
        surahName: hit.surahName,
        ayahText: hit.text,
      ),
    );
  }

  /// Warms the recitation of the ayah under the finger the moment it is touched, so the
  /// download is already under way while the menu is open.
  void _prefetch(List<List<_AyahRange>> ranges, int bi, Offset global) {
    if (bi >= _keys.length) return;
    final ctx = _keys[bi].currentContext;
    final ro = ctx?.findRenderObject();
    if (ro is! RenderParagraph) return;
    final found = _hitAyah(ro, ranges[bi], ro.globalToLocal(global));
    if (found == null) return;
    AyahAudio.prepare(_reciter, found.r.surah, found.r.ayah + 1);
  }

  /// The voice «اقرأها» uses, chosen from the ayah menu itself.
  Future<void> _pickVoice() async {
    final id = await showReciterPicker(context, widget.t, _reciter);
    if (id == null || !mounted) return;
    setState(() => _reciter = id);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('quran-reciter', id);
    } catch (_) {}
  }

  Future<void> _read(int surah, int ayah) async {
    final own = AyahAudio.hasOwnVoice(_reciter);
    final ok = await AyahAudio.play(_reciter, surah, ayah);
    if (!mounted) return;
    final msg = !ok
        ? 'مش قادر يشغّل الآية دلوقتي — اتأكد من الاتصال'
        : own
            ? 'بتتقرأ بصوت ${AyahAudio.voiceFor(_reciter)}'
            : 'قارئك المختار مالوش نسخة آية بآية، فبتتقرأ بصوت ${AyahAudio.voiceFor(_reciter)}';
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(msg, style: TextStyle(color: widget.t.text, fontSize: 13)),
      backgroundColor: widget.t.light ? const Color(0xFFFDFBF3) : const Color(0xFF16211C),
      duration: const Duration(seconds: 3),
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final t = widget.t;
    final marked = widget.marked;
    final items = page < Quran.pages.length ? Quran.pages[page] : const <({Surah s, int a})>[];
    // The page is paper: warm cream in the light themes, deep ink in the dark ones.
    // The page is tinted by the theme it sits in: warm cream in the light ones, and a
    // paper that takes its cast from the theme's own background in the dark ones.
    final paper = _paperColor;
    final ink = _inkColor;
    final juz = items.isEmpty
        ? 0
        : (items.first.a < items.first.s.juz.length ? items.first.s.juz[items.first.a] : 0);
    // The opening words of the next page, printed at the foot of this one the way a mushaf
    // tells him the reading carries on.
    var nextWords = '';
    if (page + 1 < Quran.pages.length && Quran.pages[page + 1].isNotEmpty) {
      final nx = Quran.pages[page + 1].first;
      var t0 = nx.s.ayahs[nx.a].replaceAll('\ufeff', '').trim();
      if (nx.a == 0 && nx.s.n != 1 && t0.startsWith(basmalaPrefix)) {
        t0 = t0.substring(basmalaPrefix.length).trim();
      }
      final parts = t0.split(RegExp(r'\s+')).take(4).join(' ');
      nextWords = parts;
    }

    // Built as spans so the ayah rosettes can carry the gold on their own.
    Widget plate() => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
          decoration: BoxDecoration(
            color: paper,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: t.gold.withValues(alpha: 0.6)),
          ),
          child: Text(ar('$page'),
              style: TextStyle(
                  color: t.gold,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()])),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 5),
      child: Stack(
        children: [
          // The band: a solid colour around a paper window, the way the printed page is bound.
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: _bandColor,
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.all(6),
              child: Container(
                decoration: BoxDecoration(
                  color: _paperColor,
                  border: Border.all(color: _copperColor.withValues(alpha: 0.85), width: 1.1),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              child: Column(
                children: [
                  // The band across the top of the page, with the surah centred in it.
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
                    decoration: BoxDecoration(
                      color: _bandColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      items.isEmpty ? '' : 'سورة ${items.first.s.shortName}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontFamily: 'Amiri',
                          fontWeight: FontWeight.w700,
                          color: _onBandColor,
                          fontSize: 17.5,
                          height: 1.4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(juz > 0 ? 'الجزء ${ar('$juz')}' : '',
                          style: TextStyle(
                              color: widget.t.light ? _bandColor : _copperColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [FontFeature.tabularFigures()])),
                      const Spacer(),
                      Text('صفحة ${ar('$page')}',
                          style: TextStyle(
                              color: widget.t.light ? _bandColor : _copperColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [FontFeature.tabularFigures()])),
                    ],
                  ),
                  const SizedBox(height: 3),
                  // The copper hairline where the band meets the page.
                  Container(height: 0.9, color: _copperColor.withValues(alpha: 0.75)),
                  const SizedBox(height: 3),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(2, 3, 2, 1),
                      child: LayoutBuilder(
                          builder: (ctx, box) => _sheet(box, _inkColor, t)),
                    ),
                  ),
                  // The foot of the page: its number in the middle, and the words the next
                  // page opens with, so it is plain that the surah carries on.
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      children: [
                        if (nextWords.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('تكملة الصفحة: $nextWords',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontFamily: 'AmiriQuran',
                                    color: t.gold.withValues(alpha: 0.75),
                                    fontSize: 12.5)),
                          ),
                        plate(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (marked)
            Positioned(
              top: 5,
              right: 30,
              child: SizedBox(
                width: 15,
                height: 26,
                child: CustomPaint(painter: _RibbonPainter(t.gold.withValues(alpha: 0.92))),
              ),
            ),
        ],
      ),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  final Color color;
  _RibbonPainter(this.color);

  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width, s.height)
      ..lineTo(s.width / 2, s.height - 7)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => old.color != color;
}

// ── السور ───────────────────────────────────────────────────────────────────
class SurahList extends StatefulWidget {
  final AppTheme t;

  /// Extra room under the list, for whatever floats over the page's bottom edge.
  final double extraBottom;

  /// Extra room above the first row, under the tabs.
  final double extraTop;
  const SurahList({super.key, required this.t, this.extraBottom = 0, this.extraTop = 0});

  @override
  State<SurahList> createState() => _SurahListState();
}

class _SurahListState extends State<SurahList> {
  ({int n, int a})? _mark;
  Surah? _open;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final raw = p.getString('quran-mark');
      if (raw == null || !mounted) return;
      try {
        final j = jsonDecode(raw);
        setState(() => _mark = (n: j['n'] as int, a: j['a'] as int));
      } catch (_) {}
    });
  }

  Future<void> _save(int n, int a) async {
    HapticFeedback.mediumImpact();
    final list = await savedAyahs();
    final had = list.any((m) => m.n == n && m.a == a);
    final next = List.of(list);
    if (had) {
      next.removeWhere((m) => m.n == n && m.a == a);
    } else {
      next.add((n: n, a: a));
    }
    await saveAyahs(next);
    final p = await SharedPreferences.getInstance();
    await p.setString('quran-mark', jsonEncode({'n': n, 'a': a}));
    if (mounted) setState(() => _mark = had ? null : (n: n, a: a));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    if (_open != null) return _reader(t, _open!);
    return ListView(
      primary: false,
      padding: EdgeInsets.fromLTRB(
          16, topPad(context) + ds.bar + 30 + widget.extraTop, 16, 150 + widget.extraBottom),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('القرآن الكريم',
                style: TextStyle(color: t.gold, fontSize: 26, fontWeight: FontWeight.w700)),
            const SizedBox(width: 10),
            AppIcon('book', size: 22, color: t.gold),
          ],
        ),
        const SizedBox(height: 14),
        if (_mark != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Glass(
              t: t,
              onTap: () => setState(() => _open = Quran.surahs[_mark!.n - 1]),
              child: Text(
                'متابعة القراءة: ${plainName(Quran.surahs[_mark!.n - 1].shortName)} آية ${ar('${_mark!.a + 1}')}',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.text, fontSize: 16),
              ),
            ),
          ),
        for (final s in Quran.surahs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Glass(
              t: t,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              onTap: () => setState(() => _open = s),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.glass,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: t.glassBorder),
                    ),
                    child: Text(ar('${s.n}'),
                        style: TextStyle(
                          color: t.gold,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        )),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(plainName(s.shortName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.text, fontSize: 18)),
                  ),
                  Text(ayahCount(s.ayahs.length),
                      style: TextStyle(color: t.muted, fontSize: 12.5)),
                  const SizedBox(width: 6),
                  AppIcon('chevL', size: 15, color: t.muted),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _reader(AppTheme t, Surah s) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, topPad(context) + ds.bar + 26, 16, 6),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => setState(() => _open = null),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon('chevR', size: 18, color: t.gold),
                    const SizedBox(width: 4),
                    Text('رجوع', style: TextStyle(color: t.gold, fontSize: 15)),
                  ],
                ),
              ),
              const Spacer(),
              Text(plainName(s.shortName),
                  style: TextStyle(color: t.gold, fontSize: 22, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            primary: false,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 150),
            itemCount: s.ayahs.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                if (s.n == 1 || s.n == 9) return const SizedBox(height: 6);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(basmala,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'AmiriQuran', color: t.gold, fontSize: 26)),
                );
              }
              final a = i - 1;
              final marked = _mark?.n == s.n && _mark?.a == a;
              return GestureDetector(
                onLongPress: () => _save(s.n, a),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '${s.ayahs[a]} ﴿${ar('${a + 1}')}﴾',
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: 'AmiriQuran',
                      color: marked ? t.gold : t.text,
                      fontSize: 27,
                      height: 2,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// شاشة المايك: بتفتح وهي بتسمع، وبتقفل بنفسها لما تفهم الكلام وتوديه المصحف.
/// لو مسمعتش أو مفهمتش، بتفضل مفتوحة بقول السبب وزرار «جرّب تاني» — عشان ميرجعش
/// يدوس على المايك من الأول كل مرة.
class _VoiceSheet extends StatefulWidget {
  final AppTheme t;
  const _VoiceSheet({required this.t});

  @override
  State<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<_VoiceSheet> {
  bool _busy = true;
  String? _error;
  String? _heard;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
      _heard = null;
    });
    final h = await listenOnce();
    if (!mounted) return;
    if (h.error != null) {
      setState(() {
        _busy = false;
        _error = h.error;
      });
      return;
    }
    final target = parseVoiceCommand(h.words ?? '');
    if (target == null) {
      setState(() {
        _busy = false;
        _heard = h.words;
        _error = 'understood';
      });
      return;
    }
    Navigator.of(context).pop(target);
  }

  String get _message {
    switch (_error) {
      case 'permission':
        return 'محتاج إذن المايك. دوس «جرّب تاني» وهيطلبه منك.';
      case 'no_pack':
        return 'التليفون مش لاقي حزمة العربي أوفلاين، فمش هينفع يسمعك من غير نت.\nنزّلها من إعدادات الصوت وجرّب تاني.';
      case 'nothing':
        return 'مسمعتش حاجة. قرّب المايك وجرّب تاني.';
      case 'unavailable':
        return 'التعرّف على الكلام مش متاح على التليفون ده.';
      case 'busy':
        return 'المايك مشغول. جرّب تاني بعد لحظة.';
      case 'understood':
        return 'مفهمتش${_heard == null || _heard!.isEmpty ? '' : ' «$_heard»'}.';
      case null:
        return 'بسمعك…';
      default:
        return 'حصلت مشكلة في المايك. جرّب تاني.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
        decoration: BoxDecoration(
          color: t.tabBg,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: t.glassBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                  color: t.muted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Container(
                width: 84,
                height: 84,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.gold.withValues(alpha: _busy ? 0.16 : 0.09),
                  border: Border.all(color: t.gold.withValues(alpha: 0.55), width: 1.2),
                ),
                child: AppIcon('mic', size: 34, color: t.gold),
              ),
            ),
            const SizedBox(height: 14),
            Text(_message,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: t.text, fontSize: 15, height: 1.7, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            Text('سورة الكهف · صفحة ٢٩٣ · الجزء ١٠',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.6)),
            if (!_busy) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  if (_error == 'no_pack')
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            openVoiceSettings();
                            Navigator.of(context).pop();
                          },
                          child: Container(
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: t.glassBorder),
                            ),
                            child: Text('إعدادات الصوت',
                                style: TextStyle(
                                    color: t.text,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _run,
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.gold.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: t.gold.withValues(alpha: 0.5)),
                        ),
                        child: Text('جرّب تاني',
                            style: TextStyle(
                                color: t.gold,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
