import 'package:flutter/services.dart';

/// المايك اللي في المصحف: «سورة الكهف»، «صفحة ٢٩٣»، «الجزء ١٠».
///
/// التعرف بيحصل على الجهاز نفسه (أوفلاين). لو حزمة العربي مش متنزّلة على التليفون
/// بيرجع [VoiceHeard.error] = 'no_pack'، ومفيش أي رجوع للنت.
const _voice = MethodChannel('com.hematechno.baseera/voice');

/// خطّاف للاختبارات: الكلام اللي «سمعه» المايك، أو الخطأ اللي رجع.
String? voiceTestWords;
String? voiceTestError;

class VoiceHeard {
  final String? words;

  /// permission / no_pack / nothing / busy / unavailable / failed
  final String? error;
  const VoiceHeard({this.words, this.error});
}

Future<VoiceHeard> listenOnce() async {
  final err = voiceTestError;
  if (err != null) return VoiceHeard(error: err);
  final fake = voiceTestWords;
  if (fake != null) return VoiceHeard(words: fake);
  try {
    final r = await _voice.invokeMapMethod<String, dynamic>('listen');
    final text = r?['text'] as String?;
    final e = r?['error'] as String?;
    if (text != null && text.trim().isNotEmpty) return VoiceHeard(words: text);
    return VoiceHeard(error: e ?? 'nothing');
  } catch (_) {
    return const VoiceHeard(error: 'unavailable');
  }
}

/// شاشة لغة الإدخال في النظام، ومنها تنزيل حزمة العربي.
Future<void> openVoiceSettings() async {
  try {
    await _voice.invokeMethod<bool>('settings');
  } catch (_) {}
}
