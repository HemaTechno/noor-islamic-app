import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../icons.dart';
import '../motion.dart';
import '../notifications.dart';
import '../prayer.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class HomeScreen extends StatefulWidget {
  final AppTheme t;
  final double lat;
  final double lon;
  final String sourceNote;
  final VoidCallback onThemeChanged;
  const HomeScreen({
    super.key,
    required this.t,
    required this.lat,
    required this.lon,
    required this.sourceNote,
    required this.onThemeChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final n = DateTime.now();
      if (n.day != _now.day) Notify.reschedule(Store.settings, widget.lat, widget.lon);
      setState(() => _now = n);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _toggleAlert(String k) async {
    setState(() => Store.settings.alert[k] = !(Store.settings.alert[k] ?? true));
    await Store.saveSettings();
    await Notify.reschedule(Store.settings, widget.lat, widget.lon);
  }

  Future<void> _toggleDone(String k) async {
    setState(() => Store.done['${dayKey(_now)}-$k'] = !(Store.done['${dayKey(_now)}-$k'] ?? false));
    await Store.saveDone();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final s = Store.settings;
    final today = computeDay(widget.lat, widget.lon, _now, s);
    final yesterday = computeDay(widget.lat, widget.lon, _now.subtract(const Duration(days: 1)), s);
    final tomorrow = computeDay(widget.lat, widget.lon, _now.add(const Duration(days: 1)), s);
    final next = nextPrayer(today, _now, yesterday, tomorrow);
    final left = next.time.difference(_now);
    final total = next.time.difference(next.previous).inMilliseconds;
    final progress = total <= 0 ? 0.0 : (1 - left.inMilliseconds / total).clamp(0.0, 1.0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(ds.pad, 6, ds.pad, ds.pad),
      children: [
        _header(t),
        const SizedBox(height: 14),
        _hero(t, next, left, progress),
        const SizedBox(height: 12),
        _prayers(t, today, next.key),
        const SizedBox(height: 12),
        _night(t, today),
        const SizedBox(height: 12),
        _wird(t),
        if (widget.sourceNote.isNotEmpty) ...[
          const SizedBox(height: 10),
          Center(
            child: Text(widget.sourceNote, style: TextStyle(color: t.muted, fontSize: 11)),
          ),
        ],
      ],
    );
  }

  Widget _header(AppTheme t) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(hijriText(_now, withYear: true),
                  style: TextStyle(color: t.gold, fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.4)),
              const SizedBox(height: 1),
              Text(gregText(_now), style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.4)),
            ],
          ),
          const Spacer(),
          if (Store.settings.city.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                children: [
                  AppIcon('location', size: 13, color: t.muted),
                  const SizedBox(width: 4),
                  Text(Store.settings.city, style: TextStyle(color: t.muted, fontSize: 11.5)),
                ],
              ),
            ),
        ],
      );

  Widget _hero(AppTheme t, NextPrayer next, Duration left, double progress) {
    final cells = [
      (left.inHours.clamp(0, 99), 'ساعة'),
      (left.inMinutes % 60, 'دقيقة'),
      (left.inSeconds % 60, 'ثانية'),
    ];
    return Glass(
      t: t,
      strong: true,
      radius: 26,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: t.gold, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Text('الصلاة القادمة',
                  style: TextStyle(color: t.muted, fontSize: 11.5, letterSpacing: 1.2)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _clock(next.time),
                style: TextStyle(
                  color: t.text,
                  fontSize: 42,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 7, right: 3),
                child: Text(next.time.hour < 12 ? 'ص' : 'م',
                    style: TextStyle(color: t.muted, fontSize: 14, fontWeight: FontWeight.w600)),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(prayerNames[next.key] ?? '',
                    style: TextStyle(color: t.gold, fontSize: 17, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < cells.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(':', style: TextStyle(color: t.muted.withValues(alpha: 0.6), fontSize: 13)),
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RollingNumber(
                      ar(cells[i].$1.toString().padLeft(2, '0')),
                      style: TextStyle(
                        color: t.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(cells[i].$2, style: TextStyle(color: t.muted, fontSize: 9.5, height: 1.6)),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          TideBar(progress: progress, color: t.gold, trackColor: t.text.withValues(alpha: 0.07), height: 5),
        ],
      ),
    );
  }

  Widget _prayers(AppTheme t, PrayerDay day, String nextKey) {
    final s = Store.settings;
    return Glass(
      t: t,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 14),
      child: Column(
        children: [
          for (var i = 0; i < prayerKeys.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: t.text.withValues(alpha: 0.055)),
            _row(t, prayerKeys[i], day, nextKey),
          ],
        ],
      ),
    );
  }

  Widget _row(AppTheme t, String k, PrayerDay day, String nextKey) {
    final s = Store.settings;
    final isNext = k == nextKey;
    final isDone = Store.done['${dayKey(_now)}-$k'] ?? false;
    final alertOn = (s.alert[k] ?? true) && s.alertsOn;
    final locked = !isDone && _now.isBefore(day[k]);
    final fard = k != 'sunrise';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          AppIcon(_icon(k), size: 19, color: isNext ? t.gold : (locked ? t.muted.withValues(alpha: 0.75) : t.muted)),
          const SizedBox(width: 10),
          Text(
            prayerNames[k] ?? '',
            style: TextStyle(
              color: isNext ? t.gold : t.text,
              fontSize: 15,
              fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            fmtTime(day[k]),
            style: TextStyle(
              color: isNext ? t.text : t.muted,
              fontSize: 14,
              fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (fard) ...[
            const SizedBox(width: 2),
            Pressable(
              onTap: () => _toggleAlert(k),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: AppIcon(alertOn ? 'bell' : 'bellOff',
                    size: 17, color: alertOn ? t.text.withValues(alpha: 0.85) : t.muted.withValues(alpha: 0.6)),
              ),
            ),
            const SizedBox(width: 2),
            Pressable(
              onTap: () => _toggleDone(k),
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? t.primary : Colors.transparent,
                  border: Border.all(
                    color: isDone ? t.primary : t.text.withValues(alpha: locked ? 0.12 : 0.28),
                  ),
                ),
                child: Center(
                  child: StrokeCheck(size: 14, color: Colors.white, value: isDone),
                ),
              ),
            ),
          ] else
            const SizedBox(width: 40),
        ],
      ),
    );
  }

  Widget _wird(AppTheme t) {
    final read = Store.wird.days[dayKey()] ?? 0;
    final target = Store.wird.target;
    final p = target <= 0 ? 0.0 : (read / target).clamp(0.0, 1.0);
    final done = read >= target && read > 0;
    return Glass(
      t: t,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon('book', size: 16, color: done ? t.primary : t.gold),
              const SizedBox(width: 8),
              Text('وِرد النهارده',
                  style: TextStyle(color: t.text, fontSize: 13, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('${ar('$read')} من ${ar('$target')}',
                  style: TextStyle(
                    color: done ? t.primary : t.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  )),
            ],
          ),
          const SizedBox(height: 11),
          TideBar(
            progress: p,
            color: done ? t.primary : t.gold,
            trackColor: t.text.withValues(alpha: 0.07),
            height: 4,
          ),
        ],
      ),
    );
  }

  Widget _night(AppTheme t, PrayerDay today) => Glass(
        t: t,
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
        child: Row(
          children: [
            Expanded(child: _nightCell(t, 'الثلث الأخير', fmtTime(today.lastThird))),
            Container(width: 1, height: 30, color: t.text.withValues(alpha: 0.07)),
            Expanded(child: _nightCell(t, 'منتصف الليل', fmtTime(today.midnight))),
          ],
        ),
      );

  Widget _nightCell(AppTheme t, String label, String value) => Column(
        children: [
          Text(label, style: TextStyle(color: t.muted, fontSize: 10.5)),
          const SizedBox(height: 3),
          Text(value,
              style: TextStyle(
                color: t.text,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
        ],
      );

  /// ٥:٠٧ بلا ص/م — الحرف بيترسم لوحده أصغر جنب الرقم.
  String _clock(DateTime d) {
    var h = d.hour % 12;
    if (h == 0) h = 12;
    return '${ar('$h')}:${ar(d.minute.toString().padLeft(2, '0'))}';
  }

  String _icon(String k) => switch (k) {
        'fajr' => 'moon',
        'sunrise' => 'sunrise',
        'dhuhr' => 'sun',
        'asr' => 'cloudSun',
        'maghrib' => 'sunset',
        _ => 'moon',
      };
}
