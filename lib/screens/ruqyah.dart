import 'dart:async';

import 'package:flutter/material.dart';

import '../audio.dart';
import '../icons.dart';
import '../player.dart';
import '../ruqyah_data.dart';
import '../theme.dart';
import '../widget_ui.dart';
import '../widgets.dart';

/// الرقية الشرعية صوت — قائمة مقاطع بتشتغل بالبث من أرشيف الإنترنت،
/// بنفس مشغل التلاوة ونفس الإشعار، فمفيش صوتين بيشتغلوا فوق بعض.
class RuqyahView extends StatefulWidget {
  final AppTheme t;
  const RuqyahView({super.key, required this.t});

  @override
  State<RuqyahView> createState() => _RuqyahViewState();
}

class _RuqyahViewState extends State<RuqyahView> {
  QuranPlayer? _player;
  final List<StreamSubscription> _subs = [];
  int _cur = -1;
  bool _playing = false;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;

  @override
  void initState() {
    super.initState();
    if (!audioPlugin) return;
    final p = quranPlayer;
    if (p == null) return;
    _player = p;
    _subs.add(p.positions.listen((v) {
      if (mounted) setState(() => _pos = v);
    }));
    _subs.add(p.durations.listen((d) {
      if (d != null && mounted) setState(() => _dur = d);
    }));
    _subs.add(p.playingStream.listen((v) {
      if (mounted) setState(() => _playing = v);
    }));
    _subs.add(p.mediaItem.listen((m) {
      final id = m?.id;
      final i = ruqyahTracks.indexWhere((t) => t.id == id);
      if (mounted) setState(() => _cur = i);
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _play(int i) async {
    final p = _player;
    if (p == null) return;
    if (i == _cur) {
      if (_playing) {
        await p.pause();
      } else {
        await p.play();
      }
      return;
    }
    await p.playTracks(
      album: 'الرقية الشرعية',
      artist: ruqyahReciter,
      tracks: ruqyahQueue(),
      startIndex: i,
    );
  }

  String _clock(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) return '${d.inHours}:$m:$s';
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final playingTrack = (_cur >= 0 && _cur < ruqyahTracks.length) ? ruqyahTracks[_cur] : null;

    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 150),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Glass(
            t: t,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                AppIcon('volume', size: 20, color: t.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'الرقية الشرعية بصوت القارئ $ruqyahReciter. بتشتغل بالبث مباشرة، ومحتاجة إنترنت وقت التشغيل.',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.muted, fontSize: 12, height: 1.7),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (playingTrack != null)
            Glass(
              t: t,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => _play(_cur),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: t.gold.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: AppIcon(_playing ? 'pause' : 'play', size: 20, color: t.gold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              playingTrack.title,
                              textAlign: TextAlign.right,
                              style: TextStyle(color: t.text, fontSize: 14.5, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${_clock(_pos)} / ${_dur > Duration.zero ? _clock(_dur) : '—'}',
                              textAlign: TextAlign.right,
                              style: TextStyle(color: t.muted, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AppSlider(
                    t: t,
                    value: _dur > Duration.zero ? (_pos.inMilliseconds / _dur.inMilliseconds) : 0,
                    onChanged: (v) {
                      final p = _player;
                      if (p == null || _dur <= Duration.zero) return;
                      p.seek(Duration(milliseconds: (v * _dur.inMilliseconds).round()));
                    },
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          for (var i = 0; i < ruqyahTracks.length; i++) ...[
            Glass(
              t: t,
              onTap: () => _play(i),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: (i == _cur && _playing)
                          ? t.gold.withValues(alpha: 0.20)
                          : Colors.white.withValues(alpha: 0.06),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: AppIcon(
                        (i == _cur && _playing) ? 'pause' : 'play',
                        size: 17,
                        color: (i == _cur) ? t.gold : t.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ruqyahTracks[i].title,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: i == _cur ? t.gold : t.text,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          ruqyahTracks[i].sub,
                          textAlign: TextAlign.right,
                          style: TextStyle(color: t.muted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            'المقاطع من أرشيف الإنترنت (archive.org). لو الشبكة ضعيفة أو المقطع وقف، جرّب تاني أو استخدم واي فاي.',
            textAlign: TextAlign.right,
            style: TextStyle(color: t.muted, fontSize: 11, height: 1.7),
          ),
        ],
      ),
    );
  }
}
