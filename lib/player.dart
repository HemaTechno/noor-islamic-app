import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import 'quran_audio.dart';
import 'quran_full.dart';

/// The one recitation player for the whole app: it runs inside a foreground service, so the
/// surah keeps playing with the screen off or the app closed, and the phone's media notification
/// and lock-screen controls drive it.
QuranPlayer? quranPlayer;

Future<void> initQuranPlayer() async {
  if (quranPlayer != null) return;
  quranPlayer = await AudioService.init(
    builder: QuranPlayer.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.hematechno.baseera.quran',
      androidNotificationChannelName: 'تلاوة القرآن',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );
}

class QuranPlayer extends BaseAudioHandler {
  final _p = AudioPlayer();
  Timer? _sleep;
  String _reciter = reciters.first.id;

  QuranPlayer() {
    _p.playbackEventStream.listen(
      (e) => playbackState.add(_state(e)),
      onError: (Object e, StackTrace s) {},
    );
    _p.currentIndexStream.listen((i) {
      final q = queue.value;
      if (i != null && i >= 0 && i < q.length) mediaItem.add(q[i]);
    });
    _p.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) {
        _p.pause();
      }
    });
  }

  PlaybackState _state(PlaybackEvent e) => PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (_p.playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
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
        extras: {'n': s.n, 'reciter': reciter},
      ));
    }
    queue.add(items);
    mediaItem.add(items[startIndex]);
    await _p.setAudioSources(sources, initialIndex: startIndex, initialPosition: Duration.zero);
    unawaited(_p.play());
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
}
