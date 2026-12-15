import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran_audio.dart';
import 'quran_full.dart';
import 'reciter_photos.dart';
import 'widget_bridge.dart';

/// The one recitation player for the whole app: it runs inside a foreground service, so the
/// surah keeps playing with the screen off or the app closed, and the phone's media notification
/// and lock-screen controls drive it.
QuranPlayer? quranPlayer;

/// The player widget's «±٣٠» buttons: a RemoteViews progress bar cannot be dragged, so the two
/// steps come back here and the app does the arithmetic.
const quranChannel = MethodChannel('com.hematechno.baseera/quran');

Future<void> initQuranPlayer() async {
  if (quranPlayer != null) return;
  quranPlayer = await AudioService.init(
    builder: QuranPlayer.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.hematechno.baseera.quran',
      androidNotificationChannelName: 'تلاوة القرآن',
      // Our own 24dp monochrome glyph, not the colour launcher icon scaled down.
      androidNotificationIcon: 'drawable/ic_stat_quran',
      androidNotificationClickStartsActivity: true,
      // The panel stays up when the recitation is paused, so it is always the way back to
      // play. audio_service does not allow a non-swipable notification in that mode, so the
      // panel can be swiped away instead of vanishing on its own the moment playback stops.
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
    ),
  );
  quranChannel.setMethodCallHandler((call) async {
    if (call.method == 'seekBy') {
      final ms = call.arguments;
      if (ms is int && ms != 0) {
        await quranPlayer?.seekBy(Duration(milliseconds: ms));
      }
    }
    return null;
  });
  // A tap that landed while the app was still starting.
  try {
    final pending = await quranChannel.invokeMethod<int>('pending');
    if (pending != null && pending != 0) {
      await quranPlayer?.seekBy(Duration(milliseconds: pending));
    }
  } catch (_) {}
}

class QuranPlayer extends BaseAudioHandler {
  final _p = AudioPlayer();
  Timer? _sleep;
  /// The widget's progress line is redrawn from here every couple of seconds while a surah
  /// plays: the player's own events only fire when the state changes, not as time passes.
  Timer? _tick;
  String _reciter = reciters.first.id;
  /// صورة القارئ مكتوبة كملف مرة واحدة، لأن الإشعار بيقراها من مسار مش من الأصول.
  final Map<String, Uri> _art = {};

  QuranPlayer() {
    _p.playbackEventStream.listen(
      (e) {
        playbackState.add(_state(e));
        _pushWidget();
      },
      onError: (Object e, StackTrace s) {},
    );
    _p.playingStream.listen((on) {
      _tick?.cancel();
      _tick = null;
      if (!on) return;
      _tick = Timer.periodic(const Duration(seconds: 2), (_) => _pushWidget());
    });
    // The phone's media card draws its own progress bar, and it can only do that when the
    // session reports how long the surah is. The item is built before the file is opened, so
    // the duration is filled in here the moment just_audio knows it.
    _p.durationStream.listen((d) {
      final it = mediaItem.value;
      if (d == null || d <= Duration.zero || it == null || it.duration == d) return;
      mediaItem.add(it.copyWith(duration: d));
    });
    _p.currentIndexStream.listen((i) {
      final q = queue.value;
      if (i != null && i >= 0 && i < q.length) mediaItem.add(q[i]);
      _pushWidget();
    });
    _p.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) {
        _p.pause();
      }
    });
  }

  PlaybackState _state(PlaybackEvent e) => PlaybackState(
        // Our own 24dp monochrome glyphs, drawn in the app's own stroke: the media library's
        // defaults are the stock Android triangles, which is what looked foreign on his phone.
        controls: [
          const MediaControl(
              androidIcon: 'drawable/ic_np_prev',
              label: 'السورة السابقة',
              action: MediaAction.skipToPrevious),
          if (_p.playing)
            const MediaControl(
                androidIcon: 'drawable/ic_np_pause', label: 'إيقاف مؤقت', action: MediaAction.pause)
          else
            const MediaControl(
                androidIcon: 'drawable/ic_np_play', label: 'تشغيل', action: MediaAction.play),
          const MediaControl(
              androidIcon: 'drawable/ic_np_next',
              label: 'السورة التالية',
              action: MediaAction.skipToNext),
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (_p.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: _p.playing,
        updatePosition: _p.position,
        bufferedPosition: _p.bufferedPosition,
        speed: _p.speed,
        queueIndex: e.currentIndex,
      );

  Stream<Duration> get positions => _p.positionStream;
  /// Where the recitation actually is, and how long it runs: the bar asks the player itself
  /// instead of keeping its own copy that can drift or stay at zero.
  Duration get position => _p.position;
  Duration? get duration => _p.duration;
  Stream<Duration?> get durations => _p.durationStream;
  Stream<bool> get playingStream => _p.playingStream;
  bool get playing => _p.playing;

  /// Builds the whole mushaf as a queue for one reciter, so the lock-screen next/previous walk
  /// through the surahs, then starts at [startIndex].
  Future<void> playAll({
    required String reciter,
    required int startIndex,
    required Set<int> downloaded,
  }) async {
    _reciter = reciter;
    final name = reciters.firstWhere((r) => r.id == reciter, orElse: () => reciters.first).name;
    final art = await _artFor(reciter);
    final items = <MediaItem>[];
    final sources = <AudioSource>[];
    for (final s in Quran.surahs) {
      final saved = downloaded.contains(s.n);
      sources.add(saved
          ? AudioSource.file(await Downloads.pathFor(reciter, s.n))
          : AudioSource.uri(Uri.parse(surahUrl(reciter, s.n))));
      items.add(MediaItem(
        id: '$reciter-${s.n}',
        album: 'بصيرة',
        title: s.name,
        artist: name,
        duration: null,
        artUri: art,
        extras: {'n': s.n, 'reciter': reciter},
      ));
    }
    queue.add(items);
    mediaItem.add(items[startIndex]);
    await _p.setAudioSources(sources, initialIndex: startIndex, initialPosition: Duration.zero);
    unawaited(_p.play());
  }

  /// قائمة مقاطع جاهزة (زي الرقية): بتتبني من عناوين وروابط، وبتشتغل على نفس المشغل
  /// ونفس الإشعار، فمفيش مشغل تاني بيتخانق مع التلاوة.
  Future<void> playTracks({
    required String album,
    required String artist,
    required List<({String id, String title, String url, String? path})> tracks,
    int startIndex = 0,
  }) async {
    if (tracks.isEmpty) return;
    final items = <MediaItem>[];
    final sources = <AudioSource>[];
    for (final t in tracks) {
      // لو المقطع متزلّل بنشغّله من التليفون، وإلا بنبثّه.
      final local = t.path;
      sources.add(local != null ? AudioSource.file(local) : AudioSource.uri(Uri.parse(t.url)));
      items.add(MediaItem(
        id: t.id,
        album: album,
        title: t.title,
        artist: artist,
        duration: null,
      ));
    }
    queue.add(items);
    mediaItem.add(items[startIndex]);
    await _p.setAudioSources(sources, initialIndex: startIndex, initialPosition: Duration.zero);
    unawaited(_p.play());
  }

  /// صورة القارئ كمسار ملف: الإشعار وصفحة القفل بيقروا منها الصورة اللي بتظهر جنب اسم السورة.
  /// اللي مفيش له صورة مرخّصة بيفضل من غير صورة، ومش بنحط صورة من عندنا.
  Future<Uri?> _artFor(String reciterId) async {
    if (_art.containsKey(reciterId)) return _art[reciterId];
    final asset = reciterPhoto(reciterId);
    if (asset == null) return null;
    try {
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/reciter-${reciterId.replaceAll('.', '-')}.jpg');
      if (!await f.exists()) {
        final data = await rootBundle.load(asset);
        await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
      }
      final uri = Uri.file(f.path);
      _art[reciterId] = uri;
      return uri;
    } catch (_) {
      return null;
    }
  }

  /// Stops when [d] has passed, even if the app is in the background. Null cancels it.
  void setSleepTimer(Duration? d) {
    _sleep?.cancel();
    _sleep = null;
    if (d == null) return;
    _sleep = Timer(d, () {
      _sleep = null;
      stop();
    });
  }

  Duration? get sleepRemaining => null;

  @override
  Future<void> play() => _p.play();

  @override
  Future<void> pause() => _p.pause();

  @override
  Future<void> seek(Duration position) => _p.seek(position);

  /// The widget's «−٣٠ / +٣٠» buttons land here: a drag inside a RemoteViews progress bar is not
  /// possible, so the widget offers two steps and the app does the arithmetic.
  Future<void> seekBy(Duration by) async {
    final dur = _p.duration ?? Duration.zero;
    var t = _p.position + by;
    if (t < Duration.zero) t = Duration.zero;
    if (dur > Duration.zero && t > dur) t = dur;
    await _p.seek(t);
    _pushWidget();
  }

  @override
  Future<void> stop() async {
    _sleep?.cancel();
    _sleep = null;
    await _p.stop();
    await super.stop();
  }

  @override
  Future<void> skipToNext() async {
    final i = (_p.currentIndex ?? 0) + 1;
    if (i < (queue.value.length)) await _p.seek(Duration.zero, index: i);
  }

  @override
  Future<void> skipToPrevious() async {
    final i = (_p.currentIndex ?? 0) - 1;
    if (i >= 0) await _p.seek(Duration.zero, index: i);
  }

  String get reciter => _reciter;

  /// The home widget and the lock screen are two faces of this one service: whatever changes here
  /// is written to the widget's blob so the home screen never shows a stale surah or reciter.
  void _pushWidget() {
    try {
      final item = mediaItem.value;
      final dur = _p.duration?.inMilliseconds ?? 0;
      final pos = _p.position.inMilliseconds;
      pushQuranNow(
        title: item?.title ?? '',
        reciter: item?.artist ?? '',
        playing: _p.playing,
        progress: dur <= 0 ? 0 : (pos / dur).clamp(0.0, 1.0),
        posMs: pos,
        durMs: dur,
      );
    } catch (_) {}
  }

  /// The widget's two reciter buttons are the media session's fast-forward and rewind keys:
  /// those are the only spare keys the session already listens for, and the app uses neither
  /// for seeking inside a surah.
  @override
  Future<void> fastForward() => shiftReciter(1);

  @override
  Future<void> rewind() => shiftReciter(-1);

  /// Same surah, same place, another reciter. The queue is rebuilt for the new voice, then the
  /// playhead and the playing/paused state are put back the way the person left them.
  Future<void> shiftReciter(int by) async {
    if (reciters.isEmpty) return;
    final i = reciters.indexWhere((r) => r.id == _reciter);
    final base = i < 0 ? 0 : i;
    final next = reciters[(base + by + reciters.length) % reciters.length];
    final keep = _p.currentIndex ?? 0;
    final pos = _p.position;
    final wasPlaying = _p.playing;
    final downloaded = await Downloads.list(next.id);
    await playAll(reciter: next.id, startIndex: keep, downloaded: downloaded);
    if (pos > Duration.zero) {
      try {
        await _p.seek(pos);
      } catch (_) {}
    }
    if (!wasPlaying) {
      try {
        await _p.pause();
      } catch (_) {}
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('quran-reciter', next.id);
    } catch (_) {}
    _pushWidget();
  }
}
