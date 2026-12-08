import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../audio.dart';
import '../icons.dart';
import '../quran_audio.dart';
import '../quran_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class QuranScreen extends StatefulWidget {
  final AppTheme t;
  final VoidCallback onChanged;
  const QuranScreen({super.key, required this.t, required this.onChanged});

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  String _q = '';
  bool _allReciters = false;
  int? _playing;
  String? _downloading;
  double _progress = 0;
  final Set<String> _offline = {};
  bool _loading = true;

  String get _reciter => Store.settings.reciter;

  @override
  void initState() {
    super.initState();
    _refreshOffline();
    try {
      Audio.player.onPlayerStateChanged.listen((s) {
        if (!mounted) return;
        if (s == PlayerState.completed || s == PlayerState.stopped) {
          setState(() => _playing = null);
        }
      });
    } catch (_) {}
  }

  Future<void> _refreshOffline() async {
    final set = <String>{};
    try {
      for (final s in surahs) {
        if (await Downloads.has(_reciter, s.n)) set.add('${s.n}');
      }
    } catch (_) {
      // Offline-file lookup is a nicety: if storage is unavailable the list
      // still has to open and stream.
    }
    if (!mounted) return;
    setState(() {
      _offline
        ..clear()
        ..addAll(set);
      _loading = false;
    });
  }

  Future<void> _play(Surah s) async {
    if (_playing == s.n) {
      await Audio.stop();
      setState(() => _playing = null);
      return;
    }
    setState(() => _playing = s.n);
    if (await Downloads.has(_reciter, s.n)) {
      await Audio.playFile(await Downloads.pathFor(_reciter, s.n));
    } else {
      await Audio.playUrl(surahUrl(_reciter, s.n));
    }
  }

  Future<void> _download(Surah s) async {
    final key = '$s.n';
    if (_offline.contains(key)) {
      await Downloads.remove(_reciter, s.n);
      setState(() => _offline.remove(key));
      return;
    }
    setState(() {
      _downloading = key;
      _progress = 0;
    });
    try {
      await Downloads.fetch(_reciter, s.n, onProgress: (got, total) {
        if (!mounted || total <= 0) return;
        setState(() => _progress = got / total);
      });
      if (mounted) setState(() => _offline.add(key));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('التحميل فشل: تحقق من النت', style: TextStyle(color: widget.t.text))),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final list = surahs.where((s) {
      if (_q.isEmpty) return true;
      final q = _q.trim();
      return s.name.contains(q) || s.n.toString() == q || ar('${s.n}') == q;
    }).toList();

    final shown = _allReciters ? reciters : reciters.take(5).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ds.pad, 8, ds.pad, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('القرآن الكريم', style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w800, height: 1.3)),
                  const Spacer(),
                  if (_playing != null)
                    Text(reciterById(_reciter).name.split(' ').first,
                        style: TextStyle(color: t.muted, fontSize: 11)),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [Colors.transparent, Colors.black, Colors.black],
                    stops: [0.0, 0.07, 1.0],
                  ).createShader(rect),
                  child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsetsDirectional.only(start: 18),
                  children: [
                    for (final r in shown)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: GestureDetector(
                          onTap: () {
                            setState(() => Store.settings.reciter = r.id);
                            Store.saveSettings();
                            widget.onChanged();
                            _refreshOffline();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: r.id == _reciter ? t.primary.withValues(alpha: 0.22) : t.glass,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: r.id == _reciter ? t.primary : t.glassBorder),
                            ),
                            child: Text(r.name,
                                style: TextStyle(
                                  color: r.id == _reciter ? t.text : t.muted,
                                  fontSize: 12,
                                  fontWeight: r.id == _reciter ? FontWeight.w700 : FontWeight.w500,
                                )),
                          ),
                        ),
                      ),
                    GestureDetector(
                      onTap: () => setState(() => _allReciters = !_allReciters),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        child: Text(_allReciters ? 'أقل' : 'المزيد',
                            style: TextStyle(color: t.gold, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: t.glass,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.glassBorder),
                ),
                child: Row(
                  children: [
                    AppIcon('compass', size: 15, color: t.muted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        onChanged: (v) => setState(() => _q = v),
                        style: TextStyle(color: t.text, fontSize: 13),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          hintText: 'دوّر على سورة',
                          hintStyle: TextStyle(color: t.muted, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: t.gold))
              : Glass(
                  t: t,
                  radius: 22,
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final s = list[i];
                    final key = '${s.n}';
                    final off = _offline.contains(key);
                    final playing = _playing == s.n;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _play(s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                        decoration: BoxDecoration(
                          color: playing ? t.primary.withValues(alpha: 0.14) : null,
                          border: i == list.length - 1
                              ? null
                              : Border(bottom: BorderSide(color: t.text.withValues(alpha: 0.06))),
                        ),
                        child: Row(
                          textDirection: TextDirection.rtl,
                          children: [
                            SizedBox(
                              width: 30,
                              child: Text(ar('${s.n}'),
                                  style: TextStyle(
                                      color: playing ? t.gold : t.muted,
                                      fontSize: 11.5,
                                      fontFeatures: const [FontFeature.tabularFigures()])),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.name,
                                      style: TextStyle(
                                          color: t.text,
                                          fontSize: 15,
                                          fontWeight: playing ? FontWeight.w800 : FontWeight.w600)),
                                  Text('${s.place}، ${ar('${s.ayahs}')} آية',
                                      style: TextStyle(color: t.muted, fontSize: 10.5)),
                                ],
                              ),
                            ),
                            if (_downloading == key)
                              SizedBox(
                                width: 34,
                                height: 34,
                                child: Center(
                                  child: SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        value: _progress, strokeWidth: 2, color: t.gold),
                                  ),
                                ),
                              )
                            else
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _download(s),
                                child: SizedBox(
                                  width: 38,
                                  height: 34,
                                  child: Center(
                                    child: AppIcon(off ? 'checkCircle' : 'download',
                                        size: 16, color: off ? t.primary : t.muted),
                                  ),
                                ),
                              ),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _play(s),
                              child: SizedBox(
                                width: 38,
                                height: 34,
                                child: Center(
                                  child: AppIcon(playing ? 'close' : 'volume',
                                      size: 18, color: playing ? t.gold : t.text),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
