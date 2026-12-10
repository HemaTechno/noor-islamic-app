import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart' as ja;

import '../clock.dart';
import '../icons.dart';
import '../adhan_sound.dart';
import '../notifications.dart';
import '../clock.dart';
import '../settings.dart';
import '../theme.dart';
import '../util.dart';

/// What comes up over the lock screen when the adhan or the iqama is due: the prayer, the
/// time, and one button that stops the sound. Stopping means cancelling the notification,
/// because the sound belongs to it.
class AdhanScreen extends StatefulWidget {
  const AdhanScreen({super.key, required this.t, required this.id, this.now, this.len});

  final AppTheme t;
  final int id;
  final DateTime? now;

  /// Only for renders: the real length comes from the sound file itself.
  final Duration? len;

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen> {
  static const _ch = MethodChannel('com.hematechno.baseera/adhan');

  /// How long the sound actually is, read from the file, and how much of it has gone.
  /// The number is never invented: with no measured length the bar shows no digits.
  Duration? _len;
  // The app's one clock, so a render test can hold it still.
  final _started = clockNow();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // While this screen is up, the volume keys stop the adhan (native side).
    _ch.invokeMethod('showing', {'value': true}).catchError((Object _) => null);
    // The channel's one handler lives in AdhanSound; this screen only says what to do when a
    // volume key arrives while it is up.
    AdhanSound.onStopped = _stop;
    _measure();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() {});
    });
  }

  /// The adhan and iqama sounds are files in the bundle, so their real length is readable.
  Future<void> _measure() async {
    final fake = widget.len;
    if (fake != null) {
      setState(() => _len = fake);
      return;
    }
    final st = SettingsStore.current;
    final path = _iqama
        ? (st.iqamaTone ? 'assets/sounds/iqama_tone.mp3' : 'assets/sounds/iqama_1.mp3')
        : 'assets/sounds/${st.sound[_prayerKey] ?? 'adhan_9'}.mp3';
    final p = ja.AudioPlayer();
    try {
      await p.setAsset(path);
      final d = p.duration;
      if (mounted && d != null && d.inMilliseconds > 0) setState(() => _len = d);
    } catch (_) {
      // Unreadable length: the bar still moves, the digits stay off.
    } finally {
      await p.dispose();
    }
  }

  String get _prayerKey {
    final base = _iqama ? id - 900 : id;
    final j = base % 10;
    return (j >= 0 && j < prayerKeys.length) ? prayerKeys[j] : 'fajr';
  }

  double get _frac {
    final len = _len;
    if (len == null || len.inMilliseconds <= 0) return 0;
    final gone = clockNow().difference(_started).inMilliseconds;
    return (gone / len.inMilliseconds).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _ch.invokeMethod('showing', {'value': false}).catchError((Object _) => null);
    if (identical(AdhanSound.onStopped, _stop)) AdhanSound.onStopped = null;
    super.dispose();
  }

  AppTheme get t => widget.t;
  int get id => widget.id;
  bool get _iqama => id >= 900;

  String get _prayer {
    final base = _iqama ? id - 900 : id;
    final j = base % 10;
    if (j < 0 || j >= prayerKeys.length) return '';
    return prayerNames[prayerKeys[j]] ?? '';
  }

  Future<void> _stop() async {
    HapticFeedback.mediumImpact();
    await Notify.cancel(id);
    // The sound belongs to the app's player now, so the notification alone would not stop it.
    await AdhanSound.stop();
    if (mounted) Navigator.of(context).maybePop();
  }

  Widget _bar() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 3,
        child: Stack(
          children: [
            Container(color: t.glassBorder),
            FractionallySizedBox(
              widthFactor: _frac,
              child: Container(color: t.gold),
            ),
          ],
        ),
      ),
    );
  }

  String _remaining() {
    final len = _len;
    if (len == null) return '';
    final gone = clockNow().difference(_started);
    final left = len - gone;
    if (left.isNegative) return 'خلص الصوت';
    final m = left.inMinutes;
    final sec = left.inSeconds % 60;
    return 'باقي ${ar(m)}:${ar(pad2(sec))}';
  }

  @override
  Widget build(BuildContext context) {
    final time = widget.now ?? clockNow();
    return Scaffold(
      backgroundColor: t.bgTop,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Container(
                width: 108,
                height: 108,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.gold.withValues(alpha: 0.12),
                  border: Border.all(color: t.gold.withValues(alpha: 0.35)),
                ),
                child: AppIcon(_iqama ? 'bell' : 'mosque', size: 50, color: t.gold),
              ),
              const SizedBox(height: 26),
              Text(_iqama ? 'إقامة صلاة $_prayer' : 'صلاة $_prayer',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.text, fontSize: 30, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text(fmtHM(time.hour, time.minute),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.gold, fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              Text(_iqama ? 'حان الآن وقت الإقامة' : 'حان الآن وقت الصلاة',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.muted, fontSize: 14.5, height: 1.8)),
              const SizedBox(height: 26),
              _bar(),
              if (_len != null) ...[
                const SizedBox(height: 8),
                Text(_remaining(),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: t.muted, fontSize: 12.5)),
              ],
              const Spacer(),
              GestureDetector(
                onTap: _stop,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 17),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t.gold,
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppIcon('close', size: 17, color: t.bgTop),
                      const SizedBox(width: 10),
                      Text('إيقاف الصوت',
                          style: TextStyle(
                              color: t.bgTop, fontSize: 16, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('أو أي زر من أزرار الصوت',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.muted, fontSize: 12)),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
