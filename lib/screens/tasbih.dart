import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../icons.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

const _phrases = <({String id, String text})>[
  (id: 'subhan', text: 'سبحان الله'),
  (id: 'hamd', text: 'الحمد لله'),
  (id: 'akbar', text: 'الله أكبر'),
  (id: 'tahlil', text: 'لا إله إلا الله'),
  (id: 'istighfar', text: 'أستغفر الله'),
  (id: 'salawat', text: 'اللهم صلِّ على محمد'),
];

const _targets = [33, 99, 100, 0];
const _key = 'tasbih-v2';

/// السبحة — six phrases, the same targets, the same ring, counts saved per phrase.
class TasbihView extends StatefulWidget {
  final AppTheme t;
  const TasbihView({super.key, required this.t});

  @override
  State<TasbihView> createState() => _TasbihViewState();
}

class _TasbihViewState extends State<TasbihView> {
  int idx = 0;
  int target = 33;
  Map<String, int> counts = {};
  int total = 0;
  int rounds = 0;
  String day = dayKey();
  bool _tapped = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_key);
      if (raw == null) return;
      final p = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted || _tapped) return;
      setState(() {
        counts = {
          for (final e in (p['counts'] as Map? ?? {}).entries)
            '${e.key}': (e.value as num).toInt(),
        };
        total = (p['total'] as num?)?.toInt() ?? 0;
        rounds = p['day'] == dayKey()
            ? ((p['rounds'] as num?)?.toInt() ?? 0)
            : 0;
        if (p['target'] != null) target = (p['target'] as num).toInt();
      });
    } catch (_) {}
  }

  void _save() {
    _tapped = true;
    SharedPreferences.getInstance()
        .then(
          (sp) => sp.setString(
            _key,
            jsonEncode({
              'counts': counts,
              'total': total,
              'rounds': rounds,
              'target': target,
              'day': day,
            }),
          ),
        )
        .catchError((_) {});
  }

  void _tap() {
    final id = _phrases[idx].id;
    final next = (counts[id] ?? 0) + 1;
    final goal = target;
    final hit = goal > 0 ? next % goal == 0 : next % 33 == 0;
    hit ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
    setState(() {
      counts[id] = next;
      total += 1;
      if (hit) rounds += 1;
      day = dayKey();
    });
    _save();
  }

  void _reset() {
    HapticFeedback.vibrate();
    setState(() => counts[_phrases[idx].id] = 0);
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final cur = _phrases[idx];
    final n = counts[cur.id] ?? 0;
    final goal = target;
    final inRound = goal > 0 ? n % goal : n % 33;
    final progress = goal > 0 ? inRound / goal : inRound / 33;

    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.only(top: 4, bottom: 150),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < _phrases.length; i++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => idx = i);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: i == idx ? t.primary : t.glass,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: i == idx ? t.primary : t.glassBorder,
                          ),
                        ),
                        child: Text(
                          _phrases[i].text,
                          style: TextStyle(
                            color: i == idx ? const Color(0xFF04140F) : t.muted,
                            fontSize: 13,
                            fontWeight: i == idx
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(cur.text, style: TextStyle(color: t.gold, fontSize: 26)),
          const SizedBox(height: 10),
          RingCounter(
            t: t,
            count: n,
            target: goal,
            inRound: inRound,
            progress: progress,
            // Arabic-Indic zero is a dot, so a bare ٠ reads like a bullet: say it in words.
            sub: inRound == 0
                ? 'لسه ما بدأتش'
                : '${ar('$inRound')} / ${ar('${goal > 0 ? goal : 33}')}',
            onTap: _tap,
            onLongPress: _reset,
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final g in _targets)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => target = g);
                      _save();
                    },
                    child: Container(
                      width: 54,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: target == g ? t.gold : t.glass,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: target == g ? t.gold : t.glassBorder,
                        ),
                      ),
                      child: Text(
                        g == 0 ? '∞' : ar('$g'),
                        style: TextStyle(
                          color: target == g
                              ? const Color(0xFF1A1305)
                              : t.muted,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: _stat(
                    t,
                    'repeat',
                    t.primary,
                    rounds == 0 ? 'ولا جولة' : ar('$rounds'),
                    'جولات النهارده',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _stat(
                    t,
                    'tasbih',
                    t.gold,
                    total == 0 ? 'ولا مرة' : ar('$total'),
                    'الإجمالي الكلي',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(
    AppTheme t,
    String icon,
    Color color,
    String num,
    String label,
  ) => Glass(
    t: t,
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Column(
      children: [
        AppIcon(icon, size: 18, color: color),
        const SizedBox(height: 6),
        Text(
          num,
          style: TextStyle(
            color: t.text,
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: t.muted, fontSize: 11)),
      ],
    ),
  );
}
