import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio.dart';
import '../icons.dart';
import '../player.dart';
import '../ruqyah_data.dart';
import '../ruqyah_downloads.dart';
import '../theme.dart';
import '../widget_ui.dart';
import '../widgets.dart';

/// الرقية الشرعية صوت — مقاطع بصوت القارئ علاء عقل.
/// بتشتغل بالبث، أو من التليفون بعد التنزيل، على نفس مشغل التلاوة ونفس الإشعار.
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
  Set<String> _saved = {};
  final Map<String, double> _busy = {};
  final Map<String, String> _paths = {};

  @override
  void initState() {
    super.initState();
    _loadSaved();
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

  Future<void> _loadSaved() async {
    try {
      final s = await RuqyahDownloads.list();
      final paths = <String, String>{};
      for (final id in s) {
        paths[id] = await RuqyahDownloads.pathFor(id);
      }
      if (mounted) {
        setState(() {
          _saved = s;
          _paths
            ..clear()
            ..addAll(paths);
        });
      }
    } catch (_) {}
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
      tracks: [
        for (final t in ruqyahTracks)
          (id: t.id, title: t.title, url: t.url, path: _paths[t.id]),
      ],
      startIndex: i,
    );
  }

  Future<void> _download(RuqyahTrack t) async {
    HapticFeedback.selectionClick();
    setState(() => _busy[t.id] = 0);
    final ok = await RuqyahDownloads.download(t, onProgress: (v) {
      if (mounted) setState(() => _busy[t.id] = v);
    });
    if (!mounted) return;
    setState(() => _busy.remove(t.id));
    if (ok) {
      await _loadSaved();
      if (mounted) _say('اتنزّل: ${t.title}');
    } else {
      if (mounted) _say('التنزيل ما كمّلش. جرّب تاني على واي فاي.');
    }
  }

  Future<void> _remove(RuqyahTrack t) async {
    HapticFeedback.selectionClick();
    await RuqyahDownloads.remove(t.id);
    if (!mounted) return;
    setState(() {
      _saved.remove(t.id);
      _paths.remove(t.id);
    });
  }

  void _say(String s) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(s, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13)),
      behavior: SnackBarBehavior.floating,
    ));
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
    final savedCount = _saved.length;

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
                AppIcon('heart', size: 20, color: t.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'الرقية الشرعية بصوت القارئ $ruqyahReciter. نزّل اللي عايزه مرة واحدة وبيشتغل من غير نت؛ '
                    'واللي مش متزلّل بيشتغل بالبث ($savedCount/${ruqyahTracks.length} على التليفون).',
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
                              '${_clock(_pos)} / ${_dur > Duration.zero ? _clock(_dur) : '—'}'
                              '${_saved.contains(playingTrack.id) ? ' · على التليفون' : ' · بث'}',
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _play(i),
                    child: Container(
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
                  const SizedBox(width: 8),
                  _downloadButton(t, ruqyahTracks[i]),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            'المقاطع من أرشيف الإنترنت (archive.org) ومتاحة للاستماع والتنزيل.',
            textAlign: TextAlign.right,
            style: TextStyle(color: t.muted, fontSize: 11, height: 1.7),
          ),
        ],
      ),
    );
  }

  Widget _downloadButton(AppTheme t, RuqyahTrack track) {
    final busy = _busy[track.id];
    if (busy != null) {
      return SizedBox(
        width: 34,
        height: 34,
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              value: busy > 0 ? busy : null,
              strokeWidth: 2,
              color: t.gold,
            ),
          ),
        ),
      );
    }
    final saved = _saved.contains(track.id);
    return GestureDetector(
      onTap: () => saved ? _remove(track) : _download(track),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: saved ? t.gold.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.05),
        ),
        child: Center(
          child: AppIcon(
            saved ? 'check' : 'download',
            size: 16,
            color: saved ? t.gold : t.muted,
          ),
        ),
      ),
    );
  }
}
