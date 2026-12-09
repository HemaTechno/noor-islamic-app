import 'package:audioplayers/audioplayers.dart';

/// The render tests run without the audio plugin, so nothing touches the platform channel there.
bool audioPlugin = true;

/// One player for the whole app: previews and recitation never overlap.
class Audio {
  static final AudioPlayer player = AudioPlayer();

  static const adhanSounds = <String, String>{
    'adhan_8': 'أذان ١',
    'adhan_9': 'أذان ٢',
    'adhan_10': 'أذان ٣',
  };

  static Future<void> stop() async {
    try {
      await player.stop();
    } catch (_) {}
  }

  static Future<void> playAdhan(String id) async {
    await stop();
    await player.play(AssetSource('sounds/$id.mp3'));
  }

  static Future<void> playIqama() async {
    await stop();
    await player.play(AssetSource('sounds/iqama_1.mp3'));
  }

  /// A short dhikr clip from the owner's own recordings (dhikr_1..3).
  static Future<void> playDhikr(String clip) async {
    await stop();
    await player.play(AssetSource('sounds/$clip.mp3'));
  }

  static Future<void> playUrl(String url) async {
    await stop();
    await player.play(UrlSource(url));
  }

  static Future<void> playFile(String path) async {
    await stop();
    await player.play(DeviceFileSource(path));
  }
}
