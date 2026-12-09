import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../azkar_data.dart';
import '../icons.dart';
import '../motion.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import '../clock.dart';

const _icon = {
  'morning': 'sunrise',
  'evening': 'sunset',
  'after-prayer': 'mosque',
  'sleep': 'moon',
  'wake': 'clock',
  'salawat': 'sparkles',
  'istighfar': 'heart',
  'food': 'utensils',
  'home': 'star',
  'mosque': 'cube',
  'travel': 'location',
  'distress': 'leaf',
  'tasbih': 'tasbih',
  'karb': 'flame',
  'istikharah': 'compass',
  'debt': 'hand',
};

String _todayKey() {
  final d = clockNow();
  return 'azkar-${d.year}-${pad2(d.month)}-${pad2(d.day)}';
}

/// الأذكار — حصن المسلم، فئة فئة، بعدّاد لكل ذكر بيتصفر كل يوم.
class AzkarScreen extends StatefulWidget {
  final AppTheme t;
  const AzkarScreen({super.key, required this.t});

  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> {
  AzkarCategory? _cat;
  Map<String, Map<String, int>> _store = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_todayKey());
    if (raw == null) return;
    try {
      final j = jsonDecode(raw);
      if (j is Map) {
        final out = <String, Map<String, int>>{};
        j.forEach((k, v) {
          if (v is Map) {
            out['$k'] = v.map((kk, vv) => MapEntry('$kk', vv is int ? vv : 0));
          }
        });
        if (mounted) setState(() => _store = out);
      }
    } catch (_) {}
  }

  Future<void> _write(Map<String, Map<String, int>> next) async {
    setState(() => _store = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_todayKey(), jsonEncode(next));
  }

  int _got(AzkarCategory c, int i) => _store[c.id]?['$i'] ?? 0;
  int _doneFor(AzkarCategory c) {
    var n = 0;
    for (var i = 0; i < c.items.length; i++) {
      if (_got(c, i) >= c.items[i].count) n++;
    }
    return n;
  }

  void _bump(AzkarCategory c, int i) {
    final cur = _got(c, i);
    if (cur >= c.items[i].count) return;
    final n = cur + 1;
    final finished = n >= c.items[i].count;
    finished ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
    final next = Map<String, Map<String, int>>.from(_store);
    next[c.id] = Map<String, int>.from(_store[c.id] ?? {})..['$i'] = n;
    _write(next);
  }

  void _reset(AzkarCategory c) {
    HapticFeedback.mediumImpact();
    final next = Map<String, Map<String, int>>.from(_store);
    next[c.id] = {};
    _write(next);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return _cat == null ? _grid(t) : _detail(t, _cat!);
  }

  Widget _grid(AppTheme t) {
    final completed = azkarCategories.where((c) => _doneFor(c) == c.items.length).length;
    final w = MediaQuery.of(context).size.width;
    final tileW = (w - 32 - 12) / 2;

    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(16, topPad(context) + 34, 16, 150),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('الأذكار',
                  style: TextStyle(color: t.text, fontSize: 26, fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              AppIcon('heart', size: 22, color: t.gold),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon('checkCircle', size: 16, color: completed > 0 ? t.primary : t.muted),
              const SizedBox(width: 6),
              Text('$completed من ${azkarCategories.length} مكتمل النهارده',
                  style: TextStyle(color: t.muted, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              for (final c in azkarCategories)
                SizedBox(
                  width: tileW,
                  child: Glass(
                    t: t,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                    onTap: () => setState(() => _cat = c),
                    color: _doneFor(c) == c.items.length
                        ? Color.alphaBlend(t.primary.withValues(alpha: 0.12), t.card)
                        : null,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppIcon(_icon[c.id] ?? 'heart',
                            size: 30, color: _doneFor(c) == c.items.length ? t.primary : t.gold),
                        const SizedBox(height: 8),
                        Text(c.title,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: t.text, fontSize: 15, height: 1.35)),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: tileW * 0.62,
                          child: TideBar(
                            progress: c.items.isEmpty ? 0 : _doneFor(c) / c.items.length,
                            height: 4,
                            color: _doneFor(c) == c.items.length ? t.primary : t.gold,
                            trackColor: t.glassBorder,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _doneFor(c) == c.items.length
                              ? 'تم ✓'
                              : '${_doneFor(c)} من ${c.items.length}',
                          style: TextStyle(color: t.muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text('المصدر: $azkarSource',
              style: TextStyle(color: t.muted, fontSize: 11).copyWith(color: t.muted.withValues(alpha: 0.7))),
        ],
      ),
    );
  }

  Widget _detail(AppTheme t, AzkarCategory c) {
    final done = _doneFor(c);
    final allDone = done == c.items.length;

    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(16, topPad(context) + 34, 16, 150),
      child: Column(
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: GestureDetector(
              onTap: () => setState(() => _cat = null),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon('chevR', size: 18, color: t.gold),
                    const SizedBox(width: 4),
                    Text('رجوع', style: TextStyle(color: t.gold, fontSize: 15)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(_icon[c.id] ?? 'heart', size: 24, color: t.gold),
              const SizedBox(width: 10),
              Text(c.title, style: TextStyle(color: t.text, fontSize: 22, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 14),
          Glass(
            t: t,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      allDone ? 'خلصت الأذكار كاملة' : '$done من ${c.items.length}',
                      style: TextStyle(color: t.text, fontSize: 13),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _reset(c),
                      child: Row(
                        children: [
                          AppIcon('reset', size: 14, color: t.muted),
                          const SizedBox(width: 4),
                          Text('تصفير', style: TextStyle(color: t.muted, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TideBar(
                  progress: c.items.isEmpty ? 0 : done / c.items.length,
                  height: 5,
                  color: allDone ? t.primary : t.gold,
                  trackColor: t.glassBorder,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < c.items.length; i++) _card(t, c, i),
        ],
      ),
    );
  }

  Widget _card(AppTheme t, AzkarCategory c, int i) {
    final d = c.items[i];
    final got = _got(c, i);
    final left = d.count - got;
    final isDone = left <= 0;
    final dots = d.count < 10 ? d.count : 10;
    final lit = d.count == 0 ? 0 : ((got / d.count) * dots).round();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: isDone ? 0.55 : 1,
        child: Glass(
          t: t,
          onTap: () => _bump(c, i),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(d.text,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: isDone ? t.muted : t.text,
                    fontSize: 19,
                    height: 1.9,
                  )),
              if (d.note != null && d.note!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(d.note!,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.muted, fontSize: 13, height: 1.7)),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  if (isDone)
                    Row(
                      children: [
                        AppIcon('checkCircle', size: 15, color: t.primary),
                        const SizedBox(width: 5),
                        Text('تم', style: TextStyle(color: t.primary, fontSize: 12)),
                      ],
                    )
                  else ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: t.glass,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: t.glassBorder),
                      ),
                      child: Text('المتبقي $left',
                          style: TextStyle(color: t.gold, fontSize: 12)),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        for (var k = 0; k < dots; k++)
                          Container(
                            margin: const EdgeInsetsDirectional.only(start: 3),
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: k < lit ? t.gold : t.glassBorder,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
