import 'package:flutter/services.dart';

/// The adhan is played by the app itself (a small foreground service on the Android side), not by
/// a notification channel. A channel's sound plays at the phone's own alarm volume and cannot be
/// trimmed or faded, so the level set in the app would mean nothing. Everything goes through here.
class AdhanSound {
  static const _ch = MethodChannel('com.hematechno.baseera/adhan');

  /// Plays an adhan now, for the «جرّب الصوت» button. The same player, the same level, the same
  /// fade as the real one, so what he hears here is what he will hear at the prayer.
  static Future<void> preview(String sound) async {
    try {
      await _ch.invokeMethod('play', {'sound': sound, 'preview': true});
    } catch (_) {}
  }

  /// The adhan card opened the app: the screen is what he came to see.
  static void Function()? onOpen;

  /// A volume key while the adhan screen is up stops the sound.
  static Future<void> Function()? onStopped;

  static bool _installed = false;

  /// One handler for the whole app: the screen used to set its own and would have swallowed
  /// this one, which is why the card's tap did nothing.
  static void install() {
    if (_installed) return;
    _installed = true;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'open') onOpen?.call();
      if (call.method == 'stopped') await onStopped?.call();
      return null;
    });
  }

  static Future<void> stop() async {
    try {
      await _ch.invokeMethod('stop');
    } catch (_) {}
  }

  /// Applies a new level to the sound already playing, so dragging the slider is heard at once.
  static Future<void> volume(int pct) async {
    try {
      await _ch.invokeMethod('volume', {'pct': pct});
    } catch (_) {}
  }
}
