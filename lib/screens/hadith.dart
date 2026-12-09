import 'dart:convert';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../loading.dart';
import '../asset_io.dart';
import '../icons.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

class _Hadith {
  final int n;
  final String kitab;
  final String text;
  final String rawi;
  const _Hadith(this.n, this.kitab, this.text, this.rawi);
}

const _books = <({String key, String title, String short})>[
  (key: 'bukhari', title: 'صحيح البخاري', short: 'البخاري'),
  (key: 'muslim', title: 'صحيح مسلم', short: 'مسلم'),
  (key: 'abudawud', title: 'سنن أبي داود', short: 'أبو داود'),
  (key: 'tirmidhi', title: 'سنن الترمذي', short: 'الترمذي'),
  (key: 'nasai', title: 'سنن النسائي', short: 'النسائي'),
  (key: 'ibnmajah', title: 'سنن ابن ماجه', short: 'ابن ماجه'),
];

/// The source text carries the Arabic presentation-form ligatures for the honourifics
/// (رضي الله عنه and the like). The app's fonts have no glyph for them, so they print as empty
/// boxes; expand each one to its words. Names taken from the Unicode data file.
const _ligatures = <String, String>{
  '\uFD40': 'رحمه الله',
  '\uFD41': 'رضي الله عنه',
  '\uFD42': 'رضي الله عنها',
  '\uFD43': 'رضي الله عنهم',
  '\uFD44': 'رضي الله عنهما',
  '\uFD45': 'رضي الله عنهن',
  '\uFD47': 'عليه السلام',
  '\uFD48': 'عليهم السلام',
  '\uFD49': 'عليهما السلام',
  '\uFD4A': 'عليه الصلاة والسلام',
  '\uFD4D': 'عليها السلام',
  '\uFD4E': 'تبارك وتعالى',
  '\uFDFE': 'سبحانه وتعالى',
  '\uFDFF': 'عز وجل',
};

String _readable(String s) {
  var out = s;
  _ligatures.forEach((k, v) => out = out.replaceAll(k, v));
  return out;
}

/// Search folding: strips the diacritics and unifies the letter shapes, so «الصلاه» finds «الصلاة».
String _fold(String s) => s
    .replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '')
    .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[ؤئ]'), 'ء');

/// Why a hadith came up: the search words that are actually in it. Worked out with the same
/// folding the search uses, so «الصلاه» explains itself against «الصلاة».
String _whyShown(String query, String text) {
  final words = query
      .split(RegExp(r'\s+'))
      .map((w) => w.trim())
      .where((w) => w.length > 1)
      .toSet();
  if (words.isEmpty) return '';
  final folded = _fold(text);
  final hit = <String>[];
  for (final w in words) {
    if (folded.contains(_fold(w))) hit.add(w);
    if (hit.length == 3) break;
  }
  if (hit.isEmpty) return '';
  return 'ظهرت عشان فيها: ${hit.map((w) => '«$w»').join('، ')}';
}

/// الحديث — ستة كتب، ٣٤ ألف حديث، كلها على الجهاز بدون إنترنت.
class HadithView extends StatefulWidget {
  final AppTheme t;
  const HadithView({super.key, required this.t});

  @override
  State<HadithView> createState() => _HadithViewState();
}

class _HadithViewState extends State<HadithView> {
  ({String key, String title, String short})? _book;
  String? _kitab;
  String _q = '';
  Timer? _debounce;
  List<_Hadith>? _rows;
  final _search = TextEditingController();

  Future<void> _open(({String key, String title, String short}) b) async {
    HapticFeedback.selectionClick();
    setState(() {
      _book = b;
      _rows = null;
      _kitab = null;
      _q = '';
      _search.clear();
    });
    try {
      final raw = await assetLoader('assets/hadith/${b.key}.json');
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _rows = [
          for (final j in list)
            _Hadith(
              (j['n'] as num?)?.toInt() ?? 0,
              (j['k'] as String?) ?? '',
              _readable((j['t'] as String?) ?? ''),
              _readable((j['r'] as String?) ?? ''),
            ),
        ];
      });
    } catch (_) {
      if (mounted) setState(() => _rows = []);
    }
  }

  List<({String title, int count})> _chapters() {
    final rows = _rows;
    if (rows == null) return const [];
    final map = <String, int>{};
    for (final r in rows) {
      final k = r.kitab.isEmpty ? 'غير مصنّف' : r.kitab;
      map[k] = (map[k] ?? 0) + 1;
    }
    return [for (final e in map.entries) (title: e.key, count: e.value)];
  }

  List<_Hadith> _shown() {
    final rows = _rows;
    if (rows == null) return const [];
    var list = _kitab == null
        ? rows
        : rows.where((r) => (r.kitab.isEmpty ? 'غير مصنّف' : r.kitab) == _kitab).toList();
    final s = _q.trim();
    if (s.isNotEmpty) {
      final needle = _fold(s);
      list = list
          .where((r) => _fold(r.text).contains(needle) || _fold(r.rawi).contains(needle) || '${r.n}'.contains(s))
          .toList();
    }
    return list;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    if (_book == null) return _booksView(t);
    if (_rows != null && _kitab == null && _q.isEmpty) return _chaptersView(t, _book!);
    return _listView(t, _book!);
  }

  Widget _title(AppTheme t, String title, {String? sub}) => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(title,
                  style: TextStyle(color: t.text, fontSize: 26, fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              AppIcon('book', size: 22, color: t.gold),
            ],
          ),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(sub,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.muted, fontSize: 12.5)),
            ),
        ],
      );

  Widget _booksView(AppTheme t) {
    return ListView(
      primary: false,
      padding: EdgeInsets.fromLTRB(16, topPad(context) + ds.bar + 34, 16, 150),
      children: [
        _title(t, 'الحديث', sub: 'ستة كتب، ٣٤ ألف حديث، كلها على الجهاز بدون إنترنت'),
        const SizedBox(height: 16),
        for (final b in _books)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Glass(
              t: t,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              onTap: () => _open(b),
              child: Row(
                children: [
                  AppIcon('book', size: 22, color: t.gold),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(b.title,
                        style: TextStyle(
                            color: t.text, fontSize: 17, fontWeight: FontWeight.w600)),
                  ),
                  AppIcon('chevR', size: 16, color: t.muted),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text('المصدر: مشروع open-hadith-data (رخصة CC BY 4.0)، والمتون ملك عام',
            textAlign: TextAlign.center,
            style: TextStyle(color: t.muted, fontSize: 11)),
      ],
    );
  }

  Widget _chaptersView(AppTheme t, ({String key, String title, String short}) b) {
    final ch = _chapters();
    return ListView(
      primary: false,
      padding: EdgeInsets.fromLTRB(16, topPad(context) + ds.bar + 30, 16, 150),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: GestureDetector(
            onTap: () => setState(() => _book = null),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon('chevR', size: 18, color: t.gold),
                  const SizedBox(width: 4),
                  Text('الكتب', style: TextStyle(color: t.gold, fontSize: 15)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(b.title,
            textAlign: TextAlign.center,
            style: TextStyle(color: t.text, fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text('${ar('${ch.length}')} كتاب · ${ar('${_rows!.length}')} حديث',
            textAlign: TextAlign.center, style: TextStyle(color: t.muted, fontSize: 12.5)),
        const SizedBox(height: 12),
        _searchBox(t, 'ابحث في الكتاب كله'),
        const SizedBox(height: 10),
        for (final c in ch)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Glass(
              t: t,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _kitab = c.title);
              },
              child: Row(
                children: [
                  Expanded(
                    child: Text(c.title,
                        style: TextStyle(color: t.text, fontSize: 16), maxLines: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(ar('${c.count}'), style: TextStyle(color: t.muted, fontSize: 13)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _listView(AppTheme t, ({String key, String title, String short}) b) {
    final shown = _shown();
    return ListView.builder(
      primary: false,
      padding: EdgeInsets.fromLTRB(16, topPad(context) + ds.bar + 30, 16, 150),
      itemCount: shown.length + 1,
      itemBuilder: (_, i) {
        if (i == 0) {
          return Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: GestureDetector(
                  onTap: () => setState(() {
                    _kitab = null;
                    _q = '';
                    _search.clear();
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon('chevR', size: 18, color: t.gold),
                        const SizedBox(width: 4),
                        Text(b.short, style: TextStyle(color: t.gold, fontSize: 15)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(_kitab ?? b.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              _searchBox(t, 'ابحث في الكتاب كله'),
              if (_q.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('${ar('${shown.length}')} نتيجة في ${b.short}',
                      style: TextStyle(color: t.muted, fontSize: 12.5)),
                ),
              if (_rows == null)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: BaseeraLoading(t: t, size: 34),
                )
              else if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: Column(
                    children: [
                      AppIcon('book', size: 28, color: t.muted),
                      const SizedBox(height: 10),
                      Text(_q.isNotEmpty ? 'مفيش نتيجة بالبحث ده' : 'مفيش أحاديث',
                          style: TextStyle(color: t.muted, fontSize: 13)),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
            ],
          );
        }
        final h = shown[i - 1];
        final why = _q.trim().isEmpty ? '' : _whyShown(_q, h.text);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Glass(
            t: t,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(h.text,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.text, fontSize: 17, height: 1.9)),
                const SizedBox(height: 8),
                Text(
                  '${b.short} · ${ar('${h.n}')}${h.rawi.isEmpty ? '' : ' · عن ${h.rawi}'}',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.muted, fontSize: 11.5),
                ),
                if (why.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(why,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            color: t.gold.withValues(alpha: 0.95), fontSize: 11.5)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _searchBox(AppTheme t, String hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('البحث', textAlign: TextAlign.right, style: TextStyle(color: t.muted, fontSize: 12)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: t.glass,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.glassBorder),
          ),
          child: Row(
            children: [
              AppIcon('menu', size: 16, color: t.muted),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _search,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  // Typing over 34k hadith re-filtered the whole book on every keystroke.
                  // A short pause is enough to feel instant and keeps the list smooth.
                  onChanged: (v) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 250), () {
                      if (mounted) setState(() => _q = v);
                    });
                  },
                  style: TextStyle(color: t.text, fontSize: 14),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: hint,
                    hintStyle: TextStyle(color: t.muted, fontSize: 13.5),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              if (_q.isNotEmpty)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _search.clear();
                    setState(() => _q = '');
                  },
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(child: AppIcon('close', size: 16, color: t.muted)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
