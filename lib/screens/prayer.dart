import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:convert';

import '../icons.dart';
import '../location.dart';
import '../prayer.dart';
import '../settings.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

const _five = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
const _icons = {
  'fajr': 'sunrise',
  'sunrise': 'sun',
  'dhuhr': 'sun',
  'asr': 'cloudSun',
  'maghrib': 'sunset',
  'isha': 'moon',
};

/// Everything a home shape needs. A shape is a layout choice only: the same data, the same two
/// actions (confirm a prayer, mute its alert) and the same countdown, so switching shape can never
/// change what the screen does.
class ShapeData {
  final DateTime now;
  final PrayerDay today;
  final String next;
  final DateTime nextTime;
  final double progress;
  final bool Function(String k) isDone;
  final bool Function(String k) alertOn;
  final void Function(String k) onToggleAlert;
  final void Function(String k) onToggleDone;
  final void Function() onInbox;
  final int unseen;
  final String hijri, greg, sourceNote;
  const ShapeData({
    required this.now,
    required this.today,
    required this.next,
    required this.nextTime,
    required this.progress,
    required this.isDone,
    required this.alertOn,
    required this.onToggleAlert,
    required this.onToggleDone,
    required this.onInbox,
    required this.unseen,
    required this.hijri,
    required this.greg,
    required this.sourceNote,
  });
}

class PrayerScreen extends StatefulWidget {
  final AppTheme t;
  const PrayerScreen({super.key, required this.t});

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  PrayerDay? _today;
  String _source = '';
  DateTime _now = DateTime.now();
  Map<String, bool> _done = {};
  Timer? _tick;
  double _lat = 30.0444, _lon = 31.2357;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _boot();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _boot() async {
    // First frame: the saved place and cached settings only, so the screen paints at once.
    await Loc.load();
    _lat = Loc.lat;
    _lon = Loc.lon;
    _source = Loc.fixed ? 'saved' : 'gps';
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('prayer-done');
    if (raw != null) {
      final j = jsonDecode(raw);
      if (j is Map) _done = j.map((k, v) => MapEntry('$k', v == true));
    }
    if (!mounted) return;
    setState(() {
      _today = computeDay(_lat, _lon, _now, SettingsStore.current);
      _ready = true;
    });
  }

  Future<void> _persistDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer-done', jsonEncode(_done));
  }

  void _toggleAlert(String k) {
    HapticFeedback.selectionClick();
    setState(() => SettingsStore.current.alert[k] = !(SettingsStore.current.alert[k] ?? true));
    SettingsStore.save();
  }

  Future<void> _toggleDone(String k) async {
    final today = _today!;
    final key = '${dkOf(_now)}-$k';
    final wasDone = _done[key] ?? false;
    if (wasDone) {
      setState(() => _done[key] = false);
      await _persistDone();
      return;
    }
    if (_now.isBefore(today[k])) {
      await _dialog(
        title: 'لم يحن وقت الصلاة بعد',
        body: 'تقدر تأكد صلاة ${prayerNames[k]} بعد الأذان الساعة ${fmtTime(today[k])}.',
        icon: 'clock',
      );
      return;
    }
    final yes = await _dialog(
      title: 'صلاة ${prayerNames[k]}',
      body: 'هل صلّيتها فعلاً؟ السلسلة بتحسب الصلوات الخمس كاملة.',
      icon: 'mosque',
      confirm: 'نعم، صلّيتها',
    );
    if (yes != true) return;
    HapticFeedback.mediumImpact();
    setState(() => _done[key] = true);
    await _persistDone();
  }

  Future<bool?> _dialog({
    required String title,
    required String body,
    String icon = 'info',
    String? confirm,
  }) {
    final t = widget.t;
    return showDialog<bool>(
      context: context,
      builder: (c) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          backgroundColor: t.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(icon, size: 30, color: t.gold),
                const SizedBox(height: 12),
                Text(title,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: t.text, fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(body,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: t.muted, fontSize: 13.5, height: 1.7)),
                const SizedBox(height: 18),
                if (confirm == null)
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text('تمام', style: TextStyle(color: t.primary, fontWeight: FontWeight.w700)),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: Text('لسه', style: TextStyle(color: t.muted)),
                        ),
                      ),
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: Text(confirm,
                              style: TextStyle(color: t.primary, fontWeight: FontWeight.w700)),
                        ),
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

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    if (!_ready || _today == null) {
      return Center(child: CircularProgressIndicator(color: t.gold, strokeWidth: 2.4));
    }
    final st = SettingsStore.current;
    final today = _today!;
    final yesterday = computeDay(_lat, _lon, _now.subtract(const Duration(days: 1)), st);
    final tomorrow = computeDay(_lat, _lon, _now.add(const Duration(days: 1)), st);
    final np = nextPrayer(today, _now, yesterday, tomorrow);
    final span = np.time.difference(np.previous).inMilliseconds;
    final progress = span <= 0
        ? 0.0
        : ((_now.difference(np.previous).inMilliseconds / span).clamp(0.0, 1.0));

    final data = ShapeData(
      now: _now,
      today: today,
      next: np.key,
      nextTime: np.time,
      progress: progress,
      isDone: (k) => _done['${dkOf(_now)}-$k'] ?? false,
      alertOn: (k) => (st.alert[k] ?? true) && st.alertsOn,
      onToggleAlert: _toggleAlert,
      onToggleDone: _toggleDone,
      onInbox: () {},
      unseen: 0,
      hijri: hijriText(_now, withYear: true),
      greg: gregText(_now),
      sourceNote: _source == 'gps'
          ? ''
          : _source == 'saved'
              ? 'آخر موقع محفوظ'
              : 'الموقع غير متاح، تم استخدام القاهرة',
    );

    final shape = st.homeShape;
    final body = switch (shape) {
      'list' => HomeList(d: data, t: t),
      _ => HomeRing(d: data, t: t),
    };

    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(16, topPad(context) + 20, 16, 150),
      child: body,
    );
  }
}

// ── shared pieces ────────────────────────────────────────────────────────────
class _Header extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  const _Header({required this.d, required this.t});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('بصيرة', style: TextStyle(color: t.gold, fontSize: 13, letterSpacing: 1)),
              const SizedBox(height: 4),
              Text(d.greg, style: TextStyle(color: t.text, fontSize: 17, fontWeight: FontWeight.w600)),
              Text(d.hijri, style: TextStyle(color: t.muted, fontSize: 12.5)),
            ],
          ),
        ),
        GestureDetector(
          onTap: d.onInbox,
          child: Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: t.glass,
              border: Border.all(color: t.glassBorder),
            ),
            child: AppIcon('bell', size: 20, color: t.text),
          ),
        ),
      ],
    );
  }
}

class _Check extends StatelessWidget {
  final bool on, locked;
  final VoidCallback onPress;
  final AppTheme t;
  const _Check({required this.on, required this.locked, required this.onPress, required this.t});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPress,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? t.primary : Colors.transparent,
          border: Border.all(
            color: on
                ? t.primary
                : locked
                    ? Colors.grey.withValues(alpha: 0.28)
                    : t.glassBorder,
            width: 1.4,
          ),
        ),
        child: Center(
          child: on
              ? const AppIcon('check', size: 14, color: Colors.white, stroke: 2.4)
              : locked
                  ? AppIcon('lock', size: 12, color: t.muted)
                  : const SizedBox(),
        ),
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  final String k;
  final bool small, rail, first, last;
  const _PrayerRow({required this.d, required this.t, required this.k, this.small = false, this.rail = false, this.first = false, this.last = false});

  @override
  Widget build(BuildContext context) {
    final isNext = d.next == k;
    final done = d.isDone(k);
    final locked = !done && d.now.isBefore(d.today[k]);
    final nameColor = isNext ? t.primary : (locked ? t.muted : t.text);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
      decoration: BoxDecoration(
        color: isNext && !rail ? t.primary.withValues(alpha: 0.15) : null,
        borderRadius: isNext && !rail ? BorderRadius.circular(16) : null,
      ),
      child: Row(
        children: [
          if (rail)
            SizedBox(
              width: 22,
              height: 30,
              child: CustomPaint(painter: _RailPainter(t, isNext, done, first, last)),
            ),
          Text(prayerNames[k]!,
              style: TextStyle(
                color: nameColor,
                fontSize: small ? 13 : 15,
                fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
              )),
          const SizedBox(width: 10),
          if (k != 'sunrise')
            _Check(on: done, locked: locked, onPress: () => d.onToggleDone(k), t: t),
          if (!rail) ...[
            const SizedBox(width: 8),
            AppIcon(_icons[k]!, size: 20, color: isNext ? t.primary : t.muted),
          ],
          const Spacer(),
          Text(fmtTime(d.today[k]),
              style: TextStyle(
                color: isNext ? t.text : t.muted,
                fontSize: small ? 13 : 14.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () => d.onToggleAlert(k),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: AppIcon(d.alertOn(k) ? 'bell' : 'bellOff',
                  size: 19, color: d.alertOn(k) ? t.text : t.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailPainter extends CustomPainter {
  final AppTheme t;
  final bool isNext, done, first, last;
  _RailPainter(this.t, this.isNext, this.done, this.first, this.last);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final line = Paint()
      ..color = t.glassBorder
      ..strokeWidth = 1.6;
    if (!first) canvas.drawLine(Offset(cx, 0), Offset(cx, cy), line);
    if (!last) canvas.drawLine(Offset(cx, cy), Offset(cx, size.height), line);
    final dot = Paint()..color = isNext ? t.primary : (done ? t.muted : t.card);
    canvas.drawCircle(Offset(cx, cy), 4.5, dot);
    canvas.drawCircle(
      Offset(cx, cy),
      4.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = isNext ? t.primary : (done ? t.muted : t.glassBorder),
    );
  }

  @override
  bool shouldRepaint(_RailPainter o) =>
      o.isNext != isNext || o.done != done || o.t != t || o.first != first || o.last != last;
}

class _Table extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  const _Table({required this.d, required this.t});

  @override
  Widget build(BuildContext context) {
    return Glass(
      t: t,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < _five.length; i++) ...[
            if (i > 0) Container(height: 1, color: t.glassBorder),
            _PrayerRow(d: d, t: t, k: _five[i]),
          ],
          Container(height: 1, color: t.glassBorder),
          _PrayerRow(d: d, t: t, k: 'sunrise', small: true),
        ],
      ),
    );
  }
}

class _SourceNote extends StatelessWidget {
  final String text;
  final AppTheme t;
  const _SourceNote({required this.text, required this.t});

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: t.muted, fontSize: 11.5)),
    );
  }
}

/// Ticks once a second on its own, so the rest of the screen is not rebuilt every second.
class _Countdown extends StatefulWidget {
  final DateTime target;
  const _Countdown({required this.target});

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  Timer? _t;
  late Duration _left;

  @override
  void initState() {
    super.initState();
    _left = _calc();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _left = _calc());
    });
  }

  Duration _calc() {
    final ms = widget.target.difference(DateTime.now()).inMilliseconds;
    return Duration(milliseconds: ms < 0 ? 0 : ms);
  }

  @override
  void didUpdateWidget(_Countdown old) {
    super.didUpdateWidget(old);
    if (old.target != widget.target) setState(() => _left = _calc());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      '${pad2(_left.inHours)}:${pad2(_left.inMinutes % 60)}',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }
}

String _leftWords(int h, int m) {
  String hour(int n) => n == 1 ? 'ساعة' : n == 2 ? 'ساعتين' : '${ar('$n')} ساعات';
  String min(int n) => n == 1 ? 'دقيقة' : n == 2 ? 'دقيقتين' : '${ar('$n')} دقايق';
  if (h == 0 && m == 0) return 'باقي ثواني';
  if (h == 0) return 'باقي ${min(m)}';
  if (m == 0) return 'باقي ${hour(h)}';
  return 'باقي ${hour(h)} و${min(m)}';
}

// ── shape 1: ring (default) ──────────────────────────────────────────────────
class HomeRing extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  const HomeRing({super.key, required this.d, required this.t});

  @override
  Widget build(BuildContext context) {
    final left = d.nextTime.difference(DateTime.now());
    return Column(
      children: [
        _Header(d: d, t: t),
        const SizedBox(height: 18),
        SizedBox(
          width: 204,
          height: 204,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(204, 204),
                painter: _RingProgress(t: t, value: d.progress),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('الصلاة القادمة', style: TextStyle(color: t.muted, fontSize: 11.5)),
                  const SizedBox(height: 6),
                  Text(prayerNames[d.next]!,
                      style: TextStyle(color: t.primary, fontSize: 27, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  _Countdown(target: d.nextTime),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text('الأذان ${fmtTime(d.nextTime)}', style: TextStyle(color: t.text, fontSize: 14)),
        const SizedBox(height: 4),
        Text(
          _leftWords(left.inHours < 0 ? 0 : left.inHours, left.inMinutes % 60),
          style: TextStyle(color: t.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Text('مواقيت اليوم', style: TextStyle(color: t.muted, fontSize: 12)),
            const SizedBox(width: 10),
            Expanded(child: Container(height: 1, color: t.glassBorder)),
          ],
        ),
        const SizedBox(height: 10),
        _Table(d: d, t: t),
        _SourceNote(text: d.sourceNote, t: t),
      ],
    );
  }
}

class _RingProgress extends CustomPainter {
  final AppTheme t;
  final double value;
  _RingProgress({required this.t, required this.value});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 5.0;
    final rect = Offset.zero & size;
    final c = rect.deflate(stroke / 2 + 3);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = t.glassBorder;
    canvas.drawArc(c, 0, 6.283185, false, base);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = t.primary;
    canvas.drawArc(c, -1.5707963, 6.283185 * value.clamp(0.0, 1.0), false, arc);
  }

  @override
  bool shouldRepaint(_RingProgress o) => o.value != value || o.t != t;
}

// ── shape 2: list (asymmetric hero) ──────────────────────────────────────────
class HomeList extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  const HomeList({super.key, required this.d, required this.t});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Header(d: d, t: t),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('الصلاة القادمة', style: TextStyle(color: t.muted, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(prayerNames[d.next]!,
                      style: TextStyle(color: t.primary, fontSize: 30, fontWeight: FontWeight.w700)),
                  Text('الأذان ${fmtTime(d.nextTime)}', style: TextStyle(color: t.text, fontSize: 13.5)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('باقي على الأذان', style: TextStyle(color: t.muted, fontSize: 12)),
                _Countdown(target: d.nextTime),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Text('مواقيت اليوم', style: TextStyle(color: t.muted, fontSize: 12)),
            const SizedBox(width: 10),
            Expanded(child: Container(height: 1, color: t.glassBorder)),
          ],
        ),
        const SizedBox(height: 10),
        _Table(d: d, t: t),
        _SourceNote(text: d.sourceNote, t: t),
      ],
    );
  }
}
