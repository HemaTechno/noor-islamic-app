import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'settings.dart';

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

  /// The little tone that says «اتسجّلت». Short, quiet, and silent when the phone is.
  static Future<void> playDone() async {
    if (!audioPlugin) return;
    try {
      if (!await soundAllowed()) return;
      await player.stop();
      await player.play(AssetSource('sounds/done.mp3'), volume: 0.7);
    } catch (_) {}
  }

  /// normal / vibrate / silent, straight from the phone's own ringer.
  static Future<bool> soundAllowed() async {
    try {
      final mode = await MethodChannel('com.hematechno.baseera/gallery').invokeMethod<String>('ringer');
      return mode == null || mode == 'normal';
    } catch (_) {
      return true;
    }
  }

  static Future<void> playIqama() async {
    await stop();
    await player.play(AssetSource(
        SettingsStore.current.iqamaTone ? 'sounds/iqama_tone.mp3' : 'sounds/iqama_1.mp3'));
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
