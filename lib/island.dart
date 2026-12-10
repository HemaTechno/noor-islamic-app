import 'package:flutter/services.dart';

/// The dhikr island: a compact pill the system shows as a heads-up over whatever is on the
/// screen, even with the app closed. It is a notification with a custom layout, so it needs
/// no overlay permission; the schedule lives in the native alarm so it survives the app.
class Island {
  static const _ch = MethodChannel('com.hematechno.baseera/island');

  static Future<void> showNow({String? text, int index = 0}) async {
    try {
      await _ch.invokeMethod('show', {'text': text, 'index': index});
    } catch (_) {}
  }

  static Future<void> hide() async {
    try {
      await _ch.invokeMethod('hide');
    } catch (_) {}
  }

  static Future<void> schedule(int minutes) async {
    try {
      await _ch.invokeMethod('schedule', {'minutes': minutes});
    } catch (_) {}
  }

  /// يعيد تسليح المنبه لو الأذكار شغالة. التطبيق بيناديها كل مرة يفتح.
  static Future<void> rearm() async {
    try {
      await _ch.invokeMethod('rearm');
    } catch (_) {}
  }

  static Future<void> stop() async {
    try {
      await _ch.invokeMethod('stop');
    } catch (_) {}
  }
}
