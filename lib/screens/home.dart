import 'dart:async';

import 'package:flutter/material.dart';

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
      if (n.day != _now.day) {
        Notify.reschedule(Store.settings, widget.lat, widget.lon);
      }
      setState(() => _now = n);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _toggleAlert(String k) async {
    setState(() {
      Store.settings.alert[k] = !(Store.settings.alert[k] ?? true);
    });
    await Store.saveSettings();
    await Notify.reschedule(Store.settings, widget.lat, widget.lon);
  }

  Future<void> _toggleDone(String k) async {
    final key = '${dayKey(_now)}-$k';
    setState(() {
      Store.done[key] = !(Store.done[key] ?? false);
    });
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
      padding: const EdgeInsets.fromLTRB(ds.pad, 8, ds.pad, ds.pad),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hijriText(_now, withYear: true),
                      style: TextStyle(color: t.gold, fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(gregText(_now), style: TextStyle(color: t.muted, fontSize: 12)),
                ],
              ),
            ),
            if (s.city.isNotEmpty)
              Text(s.city, style: TextStyle(color: t.muted, fontSize: 12)),
          ],
        ),
        const SizedBox(height: ds.gap),
        Glass(
          t: t,
          strong: true,
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: ds.pad),
          child: Column(
            children: [
              Text('الصلاة القادمة',
                  style: TextStyle(color: t.muted, fontSize: 12, letterSpacing: 1)),
              const SizedBox(height: 10),
              SizedBox(
                width: 190,
                height: 190,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 190,
                      height: 190,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 9,
                        color: t.gold,
                        backgroundColor: t.text.withValues(alpha: 0.07),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(prayerNames[next.key] ?? '',
                            style: TextStyle(color: t.gold, fontSize: 26, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(fmtTime(next.time),
                            style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        _countdown(t, left),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.sourceNote.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(widget.sourceNote, style: TextStyle(color: t.muted, fontSize: 11)),
              ],
            ],
          ),
        ),
        const SizedBox(height: ds.gap),
        Glass(
          t: t,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          child: Column(
            children: [
              for (final k in prayerKeys) _row(t, k, today, next.key),
            ],
          ),
        ),
        const SizedBox(height: ds.gap),
        Glass(
          t: t,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: ds.pad),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _nightCell(t, 'الثلث الأخير', fmtTime(today.lastThird)),
              Container(width: 1, height: 34, color: t.glassBorder),
              _nightCell(t, 'منتصف الليل', fmtTime(today.midnight)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _countdown(AppTheme t, Duration left) {
    final cells = [
      ((left.inHours).clamp(0, 99), 'ساعة'),
      ((left.inMinutes % 60), 'دقيقة'),
      ((left.inSeconds % 60), 'ثانية'),
    ];
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < cells.length; i++) ...[
          if (i > 0) Text(':', style: TextStyle(color: t.muted, fontSize: 14)),
          const SizedBox(width: 6),
          Column(
            children: [
              Text(ar(cells[i].$1.toString().padLeft(2, '0')),
                  style: TextStyle(color: t.text, fontSize: 16, fontWeight: FontWeight.w700)),
              Text(cells[i].$2, style: TextStyle(color: t.muted, fontSize: 9)),
            ],
          ),
          const SizedBox(width: 6),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isNext ? t.primary.withValues(alpha: 0.22) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_icon(k), size: 19, color: isNext ? t.gold : t.muted),
          ),
          const SizedBox(width: 10),
          Text(
            prayerNames[k] ?? '',
            style: TextStyle(
              color: isNext ? t.gold : (locked ? t.muted : t.text),
              fontSize: 15,
              fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          const Spacer(),
          Text(fmtTime(day[k]),
              style: TextStyle(
                color: isNext ? t.text : t.muted,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              )),
          if (k != 'sunrise') ...[
            const SizedBox(width: 6),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => _toggleAlert(k),
              icon: Icon(alertOn ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
                  size: 18, color: alertOn ? t.text : t.muted),
            ),
            GestureDetector(
              onTap: () => _toggleDone(k),
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? t.primary : Colors.transparent,
                  border: Border.all(color: isDone ? t.primary : t.glassEdge),
                ),
                child: isDone
                    ? const Icon(Icons.check, size: 15, color: Colors.white)
                    : (locked ? Icon(Icons.lock_outline, size: 12, color: t.muted) : null),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _nightCell(AppTheme t, String label, String value) => Column(
        children: [
          Text(label, style: TextStyle(color: t.muted, fontSize: 11)),
          const SizedBox(height: 3),
          Text(value, style: TextStyle(color: t.text, fontSize: 15, fontWeight: FontWeight.w700)),
        ],
      );

  IconData _icon(String k) => switch (k) {
        'fajr' => Icons.nightlight_outlined,
        'sunrise' => Icons.wb_twilight,
        'dhuhr' => Icons.wb_sunny_outlined,
        'asr' => Icons.light_mode_outlined,
        'maghrib' => Icons.wb_twilight_outlined,
        _ => Icons.dark_mode_outlined,
      };
}
