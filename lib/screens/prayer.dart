import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../loading.dart';
import '../icons.dart';
import '../location.dart';
import '../notifications.dart';
import '../prayer.dart';
import '../widget_bridge.dart';
import '../daily.dart';
import '../hijri_card.dart';
import '../hijri_carousel.dart';
import '../sunnah_card.dart';
import '../motion.dart';
import '../settings.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import '../clock.dart';
import '../audio.dart';

const _five = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
const _icons = {
  'fajr': 'sunrise',
  'sunrise': 'sun',
  'dhuhr': 'sun',
  'asr': 'cloudSun',
  'maghrib': 'sunset',
  'isha': 'moon',
};

/// The five home layouts main offers, with main's own names.
const homeShapes = <({String id, String name, String sub})>[
  (id: 'ring', name: 'حلقة', sub: 'حلقة تقدّم حوالين العدّاد، والمواقيت جدول'),
  (
    id: 'list',
    name: 'ليلي',
    sub: 'اسم الصلاة كبير والعدّاد جنبه، والمواقيت قايمة',
  ),
  (id: 'rail', name: 'عمود', sub: 'المواقيت على خط زمني رأسي بالنقط'),
  (id: 'board', name: 'لوحة', sub: 'الخمسة في صف واحد زي جدول، كله في شاشة'),
  (
    id: 'split',
    name: 'نصّين',
    sub: 'فوق غامق فيه العدّاد، وتحت المواقيت على سطر',
  ),
];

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
  DateTime _now = clockNow();
  Map<String, bool> _done = {};
  Timer? _tick;
  double _lat = 30.0444, _lon = 31.2357;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _boot();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = clockNow());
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
      try {
        final j = jsonDecode(raw);
        if (j is Map) _done = j.map((k, v) => MapEntry('$k', v == true));
      } catch (_) {}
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
    setState(
      () => SettingsStore.current.alert[k] =
          !(SettingsStore.current.alert[k] ?? true),
    );
    SettingsStore.save();
  }

  Future<void> _toggleDone(String k) async {
    final today = _today!;
    final key = '${dkOf(_now)}-$k';
    if (_done[key] ?? false) {
      setState(() => _done[key] = false);
      await _persistDone();
      return;
    }
    if (_now.isBefore(today[k])) {
      await _dialog(
        title: 'لم يحن وقت الصلاة بعد',
        body:
            'تقدر تأكد صلاة ${prayerNames[k]} بعد الأذان الساعة ${fmtTime(today[k])}.',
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
    if (SettingsStore.current.doneSound) Audio.playDone();
    setState(() => _done[key] = true);
    await _persistDone();
    // Marked done: stop the quarter-hour nudges for this prayer.
    try {
      // The five fard only: the nudges are scheduled per fard index.
      const order = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
      final idx = order.indexOf(k);
      if (idx >= 0) await Notify.cancelMissed(idx);
    } catch (_) {}
  }

  Future<void> _toggleSunnah(String k) async {
    final key = '${dkOf(_now)}-sun-$k';
    HapticFeedback.selectionClick();
    setState(() => _done[key] = !(_done[key] ?? false));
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(icon, size: 30, color: t.gold),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.muted, fontSize: 13.5, height: 1.7),
                ),
                const SizedBox(height: 18),
                if (confirm == null)
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(
                        'تمام',
                        style: TextStyle(
                          color: t.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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
                          child: Text(
                            confirm,
                            style: TextStyle(
                              color: t.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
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
      return Center(
        child: BaseeraLoading(t: t, label: 'بجهّز مواقيت النهاردة…'),
      );
    }
    final st = SettingsStore.current;
    final today = _today!;
    final yesterday = computeDay(
      _lat,
      _lon,
      _now.subtract(const Duration(days: 1)),
      st,
    );
    final tomorrow = computeDay(
      _lat,
      _lon,
      _now.add(const Duration(days: 1)),
      st,
    );
    final np = nextPrayer(today, _now, yesterday, tomorrow);
    pushWidgetData(today: today, tomorrow: tomorrow, next: np, hijri: hijriText(_now, withYear: true, maghrib: today.maghrib));
    // The standing notification: the next prayer and the wait to it, and between the adhan and
    // the iqama the wait to the iqama. It only rewrites itself when what it says changes.
    final iq = iqamaWindow(today, _now, st);
    Notify.status(
      on: st.statusNotif,
      mode: iq == null ? 'adhan' : 'iqama',
      name: prayerNames[iq?.key ?? np.key] ?? '',
      timeText: fmtTime(iq == null ? np.time : iq.at),
      at: iq == null ? np.time : iq.at,
      iqamaMins: iq == null && st.iqamaOn ? (st.iqamaMins[np.key] ?? 15) : 0,
    );
    final span = np.time.difference(np.previous).inMilliseconds;
    final progress = span <= 0
        ? 0.0
        : (_now.difference(np.previous).inMilliseconds / span).clamp(0.0, 1.0);

    final d = ShapeData(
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
      hijri: hijriText(_now, withYear: true, maghrib: today.maghrib),
      greg: gregText(_now),
      sourceNote: _source == 'gps'
          ? ''
          : _source == 'saved'
          ? 'آخر موقع محفوظ: ${Loc.label}'
          : 'الموقع غير متاح، تم استخدام ${Loc.label}',
    );

    final body = switch (st.homeShape) {
      'list' => HomeList(d: d, t: t),
      'rail' => HomeRail(d: d, t: t),
      'board' => HomeBoard(d: d, t: t),
      'split' => HomeSplit(d: d, t: t),
      _ => HomeRing(d: d, t: t),
    };

    return Stack(
      children: [
        SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(16, topPad(context) + 20, 16, 150),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The Hijri card sits first, a swipe away from the Ramadan countdown, because it is the
          // thing people open the app to look at.
          FadeSlideIn(
              index: 0,
              child: HijriCarousel(t: t, now: _now, maghrib: _today?.maghrib)),
          body,
          FadeSlideIn(index: 1, child: DailyHadithCard(t: t)),
          FadeSlideIn(index: 2, child: PrayerStreakCard(t: t, stats: streakStats(_done, _now))),
          FadeSlideIn(
            index: 3,
            child: SunnahCard(
              t: t,
              isDone: (k) => _done['${dkOf(_now)}-sun-$k'] ?? false,
              onToggle: _toggleSunnah,
            ),
          ),
          FadeSlideIn(index: 4, child: AyahOfDayCard(t: t)),
        ],
      ),
        ),
        // A short scrim over the status bar only: content scrolling under it fades out
        // instead of ending on a hard cut.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Container(
              height: 28,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [t.bgTop, t.bgTop.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        ),
      ],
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'بصيرة',
                  style: TextStyle(
                    color: t.gold,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(d.greg, style: TextStyle(color: t.muted, fontSize: 12.5)),
                const SizedBox(height: 1),
                Opacity(
                  opacity: 0.8,
                  child: Text(
                    d.hijri,
                    style: TextStyle(color: t.muted, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: d.onInbox,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: AppIcon('bell', size: 21, color: t.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _Check extends StatelessWidget {
  final bool on, locked;
  final VoidCallback onPress;
  final AppTheme t;
  const _Check({
    required this.on,
    required this.locked,
    required this.onPress,
    required this.t,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPress,
      child: Container(
        width: 22,
        height: 22,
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
              ? const AppIcon(
                  'check',
                  size: 13,
                  color: Colors.white,
                  stroke: 2.6,
                )
              : locked
              ? AppIcon('clock', size: 11, color: t.muted.withValues(alpha: 0.65))
              : Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: t.muted.withValues(alpha: 0.45),
                  ),
                ),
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
  const _PrayerRow({
    required this.d,
    required this.t,
    required this.k,
    this.small = false,
    this.rail = false,
    this.first = false,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final isNext = d.next == k;
    final done = d.isDone(k);
    final locked = !done && d.now.isBefore(d.today[k]);
    final nameColor = isNext ? t.primary : (locked ? t.muted : t.text);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: isNext && !rail ? t.primary.withValues(alpha: 0.15) : null,
        borderRadius: isNext && !rail ? BorderRadius.circular(16) : null,
      ),
      child: Row(
        children: [
          if (rail)
            SizedBox(
              width: 16,
              height: 26,
              child: CustomPaint(
                painter: _RailPainter(t, isNext, done, first, last),
              ),
            ),
          Text(
            prayerNames[k]!,
            style: TextStyle(
              color: nameColor,
              fontSize: small ? 13 : 15,
              fontWeight: isNext ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
          const SizedBox(width: 6),
          if (k != 'sunrise')
            _Check(
              on: done,
              locked: locked,
              onPress: () => d.onToggleDone(k),
              t: t,
            ),
          if (!rail) ...[
            const SizedBox(width: 8),
            AppIcon(_icons[k]!, size: 20, color: isNext ? t.primary : t.muted),
          ],
          const Spacer(),
          Text(
            fmtTime(d.today[k]),
            style: TextStyle(
              color: isNext ? t.primary : t.text,
              fontSize: small ? 13 : 15,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => d.onToggleAlert(k),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: AppIcon(
                d.alertOn(k) ? 'bell' : 'bellOff',
                size: 19,
                color: d.alertOn(k) ? t.text : t.muted,
              ),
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
      ..strokeWidth = 1.4;
    if (!first) canvas.drawLine(Offset(cx, 0), Offset(cx, cy), line);
    if (!last) canvas.drawLine(Offset(cx, cy), Offset(cx, size.height), line);
    canvas.drawCircle(
      Offset(cx, cy),
      4.5,
      Paint()..color = isNext ? t.primary : (done ? t.muted : t.bgTop),
    );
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
      o.isNext != isNext ||
      o.done != done ||
      o.t != t ||
      o.first != first ||
      o.last != last;
}

class _Table extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  const _Table({required this.d, required this.t});

  @override
  Widget build(BuildContext context) {
    return Glass(
      t: t,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < _five.length; i++) ...[
            if (i > 0)
              Opacity(
                opacity: 0.7,
                child: Container(height: 1, color: t.glassBorder),
              ),
            _PrayerRow(d: d, t: t, k: _five[i]),
          ],
          Opacity(
            opacity: 0.7,
            child: Container(height: 1, color: t.glassBorder),
          ),
          _PrayerRow(d: d, t: t, k: 'sunrise', small: true),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final AppTheme t;
  final EdgeInsets padding;
  const _SectionLabel(
    this.text, {
    required this.t,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Text(text, style: TextStyle(color: t.muted, fontSize: 12)),
  );
}

class _SourceNote extends StatelessWidget {
  final String text;
  final AppTheme t;
  const _SourceNote({required this.text, required this.t});

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Opacity(
        opacity: 0.85,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: t.muted, fontSize: 10.5),
        ),
      ),
    );
  }
}

/// Ticks once a second on its own, so the rest of the screen is not rebuilt every second.
class _Countdown extends StatefulWidget {
  final DateTime target;
  final bool short;
  final TextStyle style;
  const _Countdown({
    required this.target,
    required this.style,
    this.short = false,
  });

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
    final ms = widget.target.difference(clockNow()).inMilliseconds;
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
    final hrs = _left.inHours;
    final h = pad2(hrs);
    final m = pad2(_left.inMinutes % 60);
    final s = pad2(_left.inSeconds % 60);
    // Under an hour the hours field is dropped: «٠٠:٤٥» read as a broken clock, not a countdown.
    final text = hrs > 0
        ? (widget.short ? '${ar(h)}:${ar(m)}' : '${ar(h)}:${ar(m)}:${ar(s)}')
        : (widget.short ? ar(m) : '${ar(m)}:${ar(s)}');
    return Text(
      text,
      textDirection: TextDirection.ltr,
      style: widget.style,
    );
  }
}

String _leftWords(int h, int m) {
  String hour(int n) => n == 1
      ? 'ساعة'
      : n == 2
      ? 'ساعتين'
      : '${ar('$n')} ساعات';
  String min(int n) => n == 1
      ? 'دقيقة'
      : n == 2
      ? 'دقيقتين'
      : '${ar('$n')} دقايق';
  if (h == 0 && m == 0) return 'باقي ثواني';
  if (h == 0) return 'باقي ${min(m)}';
  if (m == 0) return 'باقي ${hour(h)}';
  return 'باقي ${hour(h)} و${min(m)}';
}

TextStyle _amiri(double size, Color color) =>
    TextStyle(fontFamily: 'Amiri', fontSize: size, color: color);

// ── 1. حلقة ─────────────────────────────────────────────────────────────────
class HomeRing extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  const HomeRing({super.key, required this.d, required this.t});

  @override
  Widget build(BuildContext context) {
    // One clock for the whole screen: the same `now` the rows use, so the header and the
    // prayer rows can never disagree about what time it is.
    final left = d.nextTime.difference(d.now);
    return Column(
      children: [
        _Header(d: d, t: t),
        const SizedBox(height: 4),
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
                  Text(
                    'الصلاة القادمة',
                    style: TextStyle(color: t.muted, fontSize: 11.5),
                  ),
                  const SizedBox(height: 2),
                  Text(prayerNames[d.next]!, style: _amiri(40, t.text)),
                  _Countdown(
                    target: d.nextTime,
                    short: true,
                    style: TextStyle(
                      color: t.primary,
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'الأذان ${fmtTime(d.nextTime)}',
          style: TextStyle(
            color: t.text,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _leftWords(left.inHours < 0 ? 0 : left.inHours, left.inMinutes % 60),
            maxLines: 1,
            softWrap: false,
            style: TextStyle(color: t.muted, fontSize: 12),
          ),
        ),
        Container(
          height: 1,
          color: t.glassBorder,
          margin: const EdgeInsets.symmetric(vertical: 14),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _SectionLabel('مواقيت اليوم', t: t),
        ),
        const SizedBox(height: 6),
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
    canvas.drawArc(
      c,
      0,
      6.283185,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = t.glassBorder,
    );
    canvas.drawArc(
      c,
      -1.5707963,
      6.283185 * value.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = t.primary,
    );
  }

  @override
  bool shouldRepaint(_RingProgress o) => o.value != value || o.t != t;
}

// ── 2. ليلي ─────────────────────────────────────────────────────────────────
class HomeList extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  const HomeList({super.key, required this.d, required this.t});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Header(d: d, t: t),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionLabel('الصلاة القادمة', t: t),
                  Text(prayerNames[d.next]!, style: _amiri(48, t.text)),
                  Text(
                    'الأذان ${fmtTime(d.nextTime)}',
                    style: TextStyle(
                      color: t.primary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'باقي على الأذان',
                  style: TextStyle(color: t.muted, fontSize: 11.5),
                ),
                _Countdown(
                  target: d.nextTime,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 34,
                    fontWeight: FontWeight.w300,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
        Container(
          height: 1,
          color: t.glassBorder,
          margin: const EdgeInsets.symmetric(vertical: 14),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _SectionLabel('مواقيت اليوم', t: t),
        ),
        const SizedBox(height: 6),
        _Table(d: d, t: t),
        _SourceNote(text: d.sourceNote, t: t),
      ],
    );
  }
}

// ── 3. عمود ─────────────────────────────────────────────────────────────────
class HomeRail extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  const HomeRail({super.key, required this.d, required this.t});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Header(d: d, t: t),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionLabel('الصلاة القادمة', t: t),
                  Text(prayerNames[d.next]!, style: _amiri(40, t.text)),
                  Text(
                    'الأذان ${fmtTime(d.nextTime)}',
                    style: TextStyle(
                      color: t.primary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'باقي على الأذان',
                  style: TextStyle(color: t.muted, fontSize: 11.5),
                ),
                _Countdown(
                  target: d.nextTime,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 30,
                    fontWeight: FontWeight.w300,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
        Container(
          height: 1,
          color: t.glassBorder,
          margin: const EdgeInsets.symmetric(vertical: 14),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 20),
          child: Column(
            children: [
              for (var i = 0; i < _five.length; i++)
                _PrayerRow(
                  d: d,
                  t: t,
                  k: _five[i],
                  rail: true,
                  first: i == 0,
                  last: i == _five.length - 1,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 20, top: 6),
          child: _PrayerRow(
            d: d,
            t: t,
            k: 'sunrise',
            small: true,
            rail: true,
            last: true,
          ),
        ),
        _SourceNote(text: d.sourceNote, t: t),
      ],
    );
  }
}

// ── 4. لوحة ─────────────────────────────────────────────────────────────────
class HomeBoard extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  const HomeBoard({super.key, required this.d, required this.t});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Header(d: d, t: t),
        SizedBox(
          width: double.infinity,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: t.glassBorder),
            ),
            child: Column(
              children: [
                Text(
                  'الصلاة القادمة',
                  style: TextStyle(color: t.muted, fontSize: 11.5),
                ),
                _Countdown(
                  target: d.nextTime,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 40,
                    fontWeight: FontWeight.w300,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  'الأذان ${fmtTime(d.nextTime)}',
                  style: TextStyle(
                    color: t.primary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 6),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: _SectionLabel('مواقيت اليوم', t: t),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.glassBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              for (var i = 0; i < _five.length; i++)
                Expanded(child: _stripCell(t, d, _five[i], first: i == 0)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: _sunriseRow(t, d),
        ),
        _SourceNote(text: d.sourceNote, t: t),
      ],
    );
  }

  Widget _stripCell(AppTheme t, ShapeData d, String k, {bool first = false}) {
    final isNext = d.next == k;
    final done = d.isDone(k);
    return GestureDetector(
      onTap: () => d.onToggleDone(k),
      onLongPress: () => d.onToggleAlert(k),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isNext ? t.primary.withValues(alpha: 0.13) : null,
          border: BorderDirectional(
            start: BorderSide(
              color: first || isNext ? Colors.transparent : t.glassBorder,
            ),
          ),
        ),
        child: Column(
          children: [
            Text(
              prayerNames[k]!,
              style: TextStyle(
                color: isNext ? t.primary : t.muted,
                fontSize: 11,
                fontWeight: isNext ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              fmtTime(d.today[k]),
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: isNext ? t.primary : t.text,
                fontSize: 12.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? t.primary : Colors.transparent,
                border: Border.all(
                  color: done ? t.primary : t.glassBorder,
                  width: 1.2,
                ),
              ),
              child: done
                  ? const Center(
                      child: AppIcon(
                        'check',
                        size: 9,
                        color: Colors.white,
                        stroke: 3,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

// ── 5. نصّين ────────────────────────────────────────────────────────────────
class HomeSplit extends StatelessWidget {
  final ShapeData d;
  final AppTheme t;
  const HomeSplit({super.key, required this.d, required this.t});

  @override
  Widget build(BuildContext context) {
    final left = d.nextTime.difference(clockNow());
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: t.glassBorder),
          ),
          child: Stack(
            children: [
              Column(
                children: [
                  Text('بصيرة', style: _amiri(16, t.gold)),
                  const SizedBox(height: 2),
                  Text(d.greg, style: TextStyle(color: t.muted, fontSize: 12)),
                  Opacity(
                    opacity: 0.85,
                    child: Text(
                      d.hijri,
                      style: TextStyle(color: t.muted, fontSize: 10.5),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'الصلاة القادمة',
                    style: TextStyle(color: t.muted, fontSize: 11.5),
                  ),
                  Text(prayerNames[d.next]!, style: _amiri(38, t.text)),
                  _Countdown(
                    target: d.nextTime,
                    style: TextStyle(
                      color: t.text,
                      fontSize: 38,
                      fontWeight: FontWeight.w300,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'الأذان ${fmtTime(d.nextTime)}',
                    style: TextStyle(
                      color: t.gold,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _leftWords(
                      left.inHours < 0 ? 0 : left.inHours,
                      left.inMinutes % 60,
                    ),
                    style: TextStyle(color: t.muted, fontSize: 11),
                  ),
                  Container(
                    width: 40,
                    height: 2,
                    margin: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(
                      color: t.gold,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ],
              ),
              PositionedDirectional(
                top: 0,
                start: 0,
                child: GestureDetector(
                  onTap: d.onInbox,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: AppIcon('bell', size: 20, color: t.muted),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              for (var i = 0; i < _five.length; i++)
                Expanded(child: _splitCell(t, d, _five[i], first: i == 0)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: _sunriseRow(t, d),
        ),
        _SourceNote(text: d.sourceNote, t: t),
      ],
    );
  }

  Widget _splitCell(AppTheme t, ShapeData d, String k, {bool first = false}) {
    final isNext = d.next == k;
    final done = d.isDone(k);
    return GestureDetector(
      onTap: () => d.onToggleDone(k),
      onLongPress: () => d.onToggleAlert(k),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(
              color: first ? Colors.transparent : t.glassBorder,
            ),
          ),
        ),
        child: Column(
          children: [
            Text(
              prayerNames[k]!,
              style: TextStyle(
                color: isNext ? t.primary : t.muted,
                fontSize: 11,
                fontWeight: isNext ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              fmtTime(d.today[k]),
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: t.text,
                fontSize: 12.5,
                fontWeight: isNext ? FontWeight.w700 : FontWeight.w400,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (done)
              Container(
                width: 4,
                height: 4,
                margin: const EdgeInsets.only(top: 5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _sunriseRow(AppTheme t, ShapeData d) {
  return Row(
    children: [
      Text(
        'الشروق',
        style: TextStyle(
          color: t.muted,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(width: 8),
      AppIcon('sun', size: 18, color: t.muted),
      const Spacer(),
      Text(
        fmtTime(d.today.sunrise),
        style: TextStyle(
          color: t.text,
          fontSize: 15,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      const SizedBox(width: 4),
      GestureDetector(
        onTap: () => d.onToggleAlert('sunrise'),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: AppIcon(
            d.alertOn('sunrise') ? 'bell' : 'bellOff',
            size: 19,
            color: d.alertOn('sunrise') ? t.text : t.muted,
          ),
        ),
      ),
    ],
  );
}
