import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../icons.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import '../clock.dart';

const _key = 'salawat-v2';
const _oldTotal = 'salawat-total';
const _targets = [10, 33, 100, 0];
const _size = 258.0;
const _r = 118.0;

class _St {
  int count;
  int total;
  int todayN;
  String day;
  int target;
  _St({this.count = 0, this.total = 0, this.todayN = 0, this.day = '', this.target = 33});

  Map<String, dynamic> toJson() => {'count': count, 'total': total, 'todayN': todayN, 'day': day, 'target': target};

  factory _St.fromJson(Map<String, dynamic> j, String today) => _St(
        count: (j['count'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
        todayN: j['day'] == today ? ((j['todayN'] as num?)?.toInt() ?? 0) : 0,
        day: today,
        target: j['target'] == 0 ? 0 : ((j['target'] as num?)?.toInt() ?? 33),
      );
}

String _today() {
  final d = clockNow();
  return '${d.year}-${pad2(d.month)}-${pad2(d.day)}';
}

/// الصلاة على النبي ﷺ — the same ring counter, the same targets, the same long-press reset.
class SalawatView extends StatefulWidget {
  final AppTheme t;
  const SalawatView({super.key, required this.t});

  @override
  State<SalawatView> createState() => _SalawatViewState();
}

class _SalawatViewState extends State<SalawatView> with SingleTickerProviderStateMixin {
  _St st = _St(day: _today());
  bool loaded = false;
  bool _tapped = false;
  late final AnimationController _flash =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 640));
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var n = _St(day: _today());
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_key);
      if (raw != null) {
        n = _St.fromJson(jsonDecode(raw) as Map<String, dynamic>, _today());
      } else {
        final old = sp.getInt(_oldTotal) ?? int.tryParse(sp.getString(_oldTotal) ?? '');
        if (old != null) n.total = old;
      }
    } catch (_) {}
    if (!mounted || _tapped) return;
    setState(() {
      st = n;
      loaded = true;
    });
  }

  void _put(_St n) {
    setState(() => st = n);
    SharedPreferences.getInstance().then((sp) => sp.setString(_key, jsonEncode(n.toJson()))).catchError((_) {});
  }

  void _tap() {
    _tapped = true;
    loaded = true;
    final sameDay = st.day == _today();
    final count = st.count + 1;
    final hit = st.target > 0 && count % st.target == 0;
    hit ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
    setState(() => _scale = 0.94);
    Future.delayed(const Duration(milliseconds: 60), () {
      if (mounted) setState(() => _scale = 1);
    });
    if (hit && !reduceMotion(context)) _flash.forward(from: 0);
    _put(_St(
      count: count,
      total: st.total + 1,
      todayN: (sameDay ? st.todayN : 0) + 1,
      day: _today(),
      target: st.target,
    ));
  }

  void _reset() {
    HapticFeedback.vibrate();
    _put(_St(count: 0, total: st.total, todayN: st.todayN, day: st.day, target: st.target));
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final inRound = st.target > 0 ? st.count % st.target : st.count % 100;
    final progress = st.target > 0 ? inRound / st.target : math.min(1.0, inRound / 100);

    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 150),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        Text('اللهم صلِّ وسلِّم على نبينا محمد ﷺ',
            textAlign: TextAlign.center,
            style: TextStyle(color: t.gold, fontSize: 24, height: 1.58)),
        const SizedBox(height: 6),
        Text('اضغط على الدائرة للعد، واضغط مطولًا للتصفير',
            textAlign: TextAlign.center, style: TextStyle(color: t.muted, fontSize: 12)),
        const SizedBox(height: 16),
        Center(
          child: AnimatedScale(
            scale: _scale,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            child: GestureDetector(
              onTap: _tap,
              onLongPress: _reset,
              child: SizedBox(
                width: _size,
                height: _size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _RingPainter(t: t, progress: progress)),
                    ),
                    AnimatedBuilder(
                      animation: _flash,
                      builder: (context, _) {
                        final v = _flash.isAnimating
                            ? ((1 - (_flash.value - 0.2).abs() * 1.6).clamp(0.0, 1.0) * 0.35).toDouble()
                            : 0.0;
                        return IgnorePointer(
                          child: Container(
                            width: _size,
                            height: _size,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: t.gold.withValues(alpha: v),
                            ),
                          ),
                        );
                      },
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          ar(st.count),
                          style: TextStyle(
                            color: t.text,
                            fontSize: 78,
                            fontWeight: FontWeight.w200,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (st.target > 0)
                          Text('${ar(inRound)} / ${ar(st.target)}',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(color: t.muted, fontSize: 14)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final target in _targets)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: GestureDetector(
                  onTap: () => _put(_St(
                    count: st.count,
                    total: st.total,
                    todayN: st.todayN,
                    day: st.day,
                    target: target,
                  )),
                  child: Container(
                    width: 54,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: st.target == target ? t.gold : t.glass,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: st.target == target ? t.gold : t.glassBorder),
                    ),
                    child: Text(
                      target == 0 ? '∞' : ar(target),
                      style: TextStyle(
                        color: st.target == target ? const Color(0xFF1A1305) : t.muted,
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
        Row(
          children: [
            Expanded(child: _stat(t, 'sparkles', t.primary, ar(st.todayN), 'النهارده')),
            const SizedBox(width: 12),
            Expanded(child: _stat(t, 'repeat', t.gold, ar(st.total), 'الإجمالي الكلي')),
          ],
        ),
        ],
      ),
    );
  }

  Widget _stat(AppTheme t, String icon, Color color, String num, String label) => Glass(
        t: t,
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          children: [
            AppIcon(icon, size: 18, color: color),
            const SizedBox(height: 6),
            Text(num, style: TextStyle(color: t.text, fontSize: 22, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: t.muted, fontSize: 11)),
          ],
        ),
      );
}

class _RingPainter extends CustomPainter {
  final AppTheme t;
  final double progress;
  _RingPainter({required this.t, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..color = t.glassBorder;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = t.gold;
    canvas.drawCircle(c, _r, track);
    canvas.drawArc(Rect.fromCircle(center: c, radius: _r), -math.pi / 2, 2 * math.pi * progress, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.progress != progress || old.t.id != t.id;
}
