import 'dart:async';
import 'dart:math' as math;

import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../compass.dart';
import '../icons.dart';
import '../location.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

/// Off in the render tests: the sensors plugin has no implementation there, and the dial's layout is
/// what those tests are checking.
bool qiblaSensors = true;

/// A fixed heading the render tests can pose the dial with, since there are no sensors there.
double? qiblaTestHeading;

const _R = 126.0;
const _S = _R * 2 + 64;

/// القبلة — بوصلة بالبوصلة الحقيقية للجهاز، مع ضبط يدوي لو الجهاز مظبوط على غير الشمال.
class QiblaView extends StatefulWidget {
  final AppTheme t;
  const QiblaView({super.key, required this.t});

  @override
  State<QiblaView> createState() => _QiblaViewState();
}

class _QiblaViewState extends State<QiblaView> {
  double? _qibla;
  double? _heading;
  int? _dist;
  String _msg = '';
  double _offset = 0;

  StreamSubscription<AccelerometerEvent>? _accSub;
  StreamSubscription<MagnetometerEvent>? _magSub;
  V3? _acc, _mag;
  double? _smooth;
  DateTime _lastPaint = DateTime.fromMillisecondsSinceEpoch(0);
  bool _aligned = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final prefs = await SharedPreferences.getInstance();
    _offset = prefs.getDouble('qibla-offset') ?? 0;
    await Loc.load();
    if (!mounted) return;
    setState(() {
      _qibla = adhan.Qibla.qibla(adhan.Coordinates(Loc.lat, Loc.lon));
      _dist = kmToKaaba(Loc.lat, Loc.lon);
      if (Loc.fixed) _msg = 'بنستخدم آخر موقع محفوظ';
    });
    _listen();
  }

  void _listen() {
    if (!qiblaSensors) return;
    try {
      _accSub = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
        _acc = lowPass(_acc, V3(e.x, e.y, e.z), 0.3);
      }, onError: (_) {});
      _magSub = magnetometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
        _mag = lowPass(_mag, V3(e.x, e.y, e.z), 0.4);
        final m = _mag;
        if (m == null) return;
        var raw = _acc == null ? null : headingFrom(_acc!, m);
        raw ??= ((math.atan2(m.y, m.x) * 180 / math.pi - 90) + 360) % 360;
        final next = smoothAngle(_smooth, raw);
        if (next == _smooth) return;
        _smooth = next;
        final now = DateTime.now();
        if (now.difference(_lastPaint).inMilliseconds < 60) return;
        _lastPaint = now;
        if (!mounted) return;
        final q = _qibla;
        final al = q != null && qiblaDelta((q + _offset + 360) % 360, next).abs() <= 5;
        if (al && !_aligned) HapticFeedback.mediumImpact();
        setState(() {
          _heading = next;
          _aligned = al;
        });
      }, onError: (_) {});
    } catch (_) {
      setState(() => _msg = 'جهازك مافيهوش بوصلة. استخدم الزاوية المكتوبة تحت.');
    }
  }

  @override
  void dispose() {
    _accSub?.cancel();
    _magSub?.cancel();
    super.dispose();
  }

  void _nudge(double d) {
    HapticFeedback.selectionClick();
    final v = (_offset + d).clamp(-90.0, 90.0);
    setState(() => _offset = v);
    SharedPreferences.getInstance().then((p) => p.setDouble('qibla-offset', v));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final heading = _heading ?? qiblaTestHeading;
    final target = _qibla == null ? 0.0 : (_qibla! + _offset + 360) % 360;
    final delta = heading == null ? 0.0 : qiblaDelta(target, heading);
    final ad = delta.abs();
    final aligned = heading != null && ad <= 5;
    final ring = aligned ? const Color(0xFF3DDC97) : t.gold;
    final kOp = heading == null
        ? 0.2
        : ad <= 5
            ? 1.0
            : ad >= 20
                ? 0.2
                : 1 - ((ad - 5) / 15) * 0.8;
    final shown = heading == null
        ? '···'
        : '${delta < 0 ? '-' : ''}${ar('${ad.round()}')}°';

    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(20, topPad(context) + ds.bar + 34, 20, 150),
      child: Column(
        children: [
          Opacity(opacity: kOp, child: _Kaaba(rings: aligned, t: t)),
          const SizedBox(height: 6),
          SizedBox(
            width: _S,
            height: _S,
            child: CustomPaint(
              painter: _DialPainter(
                t: t,
                delta: delta,
                showNeedle: heading != null,
                aligned: aligned,
                ring: ring,
              ),
            ),
          ),
          Text(shown,
              textDirection: TextDirection.ltr,
              style: TextStyle(color: aligned ? ring : t.text, fontSize: 44, fontWeight: FontWeight.w300)),
          Text(
            heading == null
                ? 'جاري قراءة البوصلة'
                : aligned
                    ? 'انت في اتجاه القبلة'
                    : 'زاوية الجهاز مع القبلة',
            textAlign: TextAlign.center,
            style: TextStyle(color: aligned ? ring : t.text, fontSize: 15),
          ),
          const SizedBox(height: 8),
          Text(
            _qibla == null
                ? '···'
                : 'زاوية القبلة ${ar('${target.round()}')}° من الشمال · المسافة لمكة ${ar('${_dist ?? 0}')} كم',
            textAlign: TextAlign.center,
            style: TextStyle(color: t.muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Glass(
            t: t,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                _calBtn(t, 'minus', () => _nudge(-2)),
                Expanded(
                  child: Text(
                    _offset > 0 ? 'ضبط يدوي +${ar('${_offset.round()}')}°' : 'ضبط يدوي ${ar('${_offset.round()}')}°',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: t.text, fontSize: 13.5),
                  ),
                ),
                _calBtn(t, 'plus', () => _nudge(2)),
              ],
            ),
          ),
          if (_msg.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_msg,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.muted, fontSize: 11, height: 1.6)),
            ),
        ],
      ),
    );
  }

  Widget _calBtn(AppTheme t, String icon, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: t.glass,
            border: Border.all(color: t.glassBorder),
          ),
          child: Center(child: AppIcon(icon, size: 16, color: t.text)),
        ),
      );
}

class _DialPainter extends CustomPainter {
  final AppTheme t;
  final double delta;
  final bool showNeedle, aligned;
  final Color ring;
  _DialPainter({
    required this.t,
    required this.delta,
    required this.showNeedle,
    required this.aligned,
    required this.ring,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 2;
    final center = Offset(c, c);
    double rad(double deg) => (deg - 90) * math.pi / 180;
    Offset pt(double deg, double r) => Offset(c + r * math.cos(rad(deg)), c + r * math.sin(rad(deg)));

    // fixed dial: a tick every 5°, longer and brighter every 30°
    for (var a = 5; a < 360; a += 5) {
      final major = a % 30 == 0;
      final p1 = pt(a.toDouble(), _R - 4);
      final p2 = pt(a.toDouble(), _R - (major ? 20 : 12));
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = t.text.withValues(alpha: major ? 0.8 : 0.4)
          ..strokeWidth = major ? 2.2 : 1
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawLine(
      pt(0, _R - 4),
      pt(0, _R - 30),
      Paint()
        ..color = t.text
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );

    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var a = 0; a < 360; a += 30) {
      tp.text = TextSpan(
        text: ar('$a'),
        style: TextStyle(fontFamily: 'UI', color: t.muted, fontSize: 13),
      );
      tp.layout();
      final p = pt(a.toDouble(), _R - 42);
      tp.paint(canvas, Offset(p.dx - tp.width / 2, p.dy - tp.height / 2));
    }

    if (aligned) {
      canvas.drawCircle(
        center,
        _R + 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..color = ring.withValues(alpha: 0.3),
      );
    }

    // the wedge from north round to the qibla direction
    if (showNeedle && delta.abs() >= 0.5) {
      final r = _R - 22;
      final rect = Rect.fromCircle(center: center, radius: r);
      final start = -math.pi / 2;
      canvas.drawPath(
        Path()
          ..moveTo(c, c)
          ..arcTo(rect, start, delta * math.pi / 180, false)
          ..close(),
        Paint()..color = ring.withValues(alpha: 0.22),
      );
    }

    canvas.drawCircle(center, 5.5, Paint()..color = ring);

    if (showNeedle) {
      canvas.save();
      canvas.translate(c, c);
      canvas.rotate(delta * math.pi / 180);
      canvas.translate(-c, -c);
      canvas.drawLine(
        Offset(c, c),
        Offset(c, c - (_R - 24)),
        Paint()
          ..color = ring.withValues(alpha: 0.55)
          ..strokeWidth = 1.6,
      );
      final tip = Path()
        ..moveTo(c, c - (_R + 26))
        ..lineTo(pt(-5.2, _R + 9).dx, pt(-5.2, _R + 9).dy)
        ..lineTo(pt(5.2, _R + 9).dx, pt(5.2, _R + 9).dy)
        ..close();
      canvas.drawPath(tip, Paint()..color = ring);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_DialPainter o) =>
      o.delta != delta || o.showNeedle != showNeedle || o.aligned != aligned || o.t != t;
}

/// The Kaaba itself, drawn: a lit cube with the gold band, and soft rings when you are facing it.
class _Kaaba extends StatelessWidget {
  final bool rings;
  final AppTheme t;
  const _Kaaba({required this.rings, required this.t});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 135,
      child: CustomPaint(painter: _KaabaPainter(rings: rings, t: t)),
    );
  }
}

class _KaabaPainter extends CustomPainter {
  final bool rings;
  final AppTheme t;
  _KaabaPainter({required this.rings, required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    double x(double v) => v / 200 * w;
    double y(double v) => v / 180 * h;

    if (rings) {
      for (var k = 0; k < 4; k++) {
        final rx = [98.0, 80.0, 62.0, 44.0][k];
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x(100), y(148)), width: x(rx * 2), height: y(rx * 0.6)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = t.gold.withValues(alpha: 0.4 - k * 0.08),
        );
      }
    }

    Path poly(List<Offset> pts, {bool close = true}) {
      final p = Path()..moveTo(x(pts.first.dx), y(pts.first.dy));
      for (final q in pts.skip(1)) {
        p.lineTo(x(q.dx), y(q.dy));
      }
      if (close) p.close();
      return p;
    }

    void fill(List<Offset> pts, Color color, {double opacity = 1, Color? stroke}) {
      final path = poly(pts);
      canvas.drawPath(
          path, Paint()..color = color.withValues(alpha: opacity)..style = PaintingStyle.fill);
      if (stroke != null) {
        canvas.drawPath(
            path,
            Paint()
              ..color = stroke
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2);
      }
    }

    fill(const [Offset(100, 12), Offset(178, 42), Offset(100, 72), Offset(22, 42)],
        const Color(0xFFC9C6BC), stroke: const Color(0xFF6B6A63));
    fill(const [Offset(22, 42), Offset(100, 72), Offset(100, 150), Offset(22, 120)],
        const Color(0xFF1D1D20));
    fill(const [Offset(100, 72), Offset(178, 42), Offset(178, 120), Offset(100, 150)],
        const Color(0xFF101012));
    fill(const [Offset(22, 68), Offset(100, 98), Offset(100, 110), Offset(22, 80)], t.gold);
    fill(const [Offset(100, 98), Offset(178, 68), Offset(178, 80), Offset(100, 110)], t.gold,
        opacity: 0.85);
    fill(const [Offset(22, 104), Offset(100, 134), Offset(100, 150), Offset(22, 120)],
        const Color(0xFF9C8656));
    fill(const [Offset(100, 134), Offset(178, 104), Offset(178, 120), Offset(100, 150)],
        const Color(0xFF7F6D45));
  }

  @override
  bool shouldRepaint(_KaabaPainter o) => o.rings != rings || o.t != t;
}
