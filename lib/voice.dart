import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// المايك اللي في المصحف: «سورة الكهف»، «صفحة ٢٩٣»، «الجزء ١٠».
///
/// التعرف بيحصل على الجهاز نفسه (أوفلاين). لو حزمة العربي مش متنزّلة على التليفون
/// بيرجع [VoiceHeard.error] = 'no_pack'، ومفيش أي رجوع للنت.
const _voice = MethodChannel('com.hematechno.baseera/voice');

/// خطّاف للاختبارات: الكلام اللي «سمعه» المايك، أو الخطأ اللي رجع.
String? voiceTestWords;
String? voiceTestError;

/// اللي المايك بيسمعه ولسه بيسمع، حرف بحرف. الشاشة بتعرضه عشان الشخص يشوف إنه شغال،
/// مش يستنى آخر الكلام ويطلع له «مسمعتش حاجة».
final ValueNotifier<String> voiceLiveWords = ValueNotifier<String>('');

/// مستوى الصوت من ٠ لـ ١، بيتحرك مع الكلام.
final ValueNotifier<double> voiceLevel = ValueNotifier<double>(0);

bool _voiceHook = false;

void _hookVoice() {
  if (_voiceHook) return;
  _voiceHook = true;
  _voice.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'partial':
        final t = (call.arguments as String?)?.trim() ?? '';
        if (t.isNotEmpty) voiceLiveWords.value = t;
        break;
      case 'level':
        final v = (call.arguments as num?)?.toDouble() ?? 0;
        // rmsdB من -2 لـ 10 تقريباً: بنحوّله لنسبة تتحرك بين ٠ و١.
        voiceLevel.value = ((v + 2) / 12).clamp(0.0, 1.0);
        break;
    }
    return null;
  });
}

class VoiceHeard {
  final String? words;

  /// permission / no_pack / nothing / busy / unavailable / failed
  final String? error;
  const VoiceHeard({this.words, this.error});
}

Future<VoiceHeard> listenOnce() async {
  _hookVoice();
  voiceLiveWords.value = '';
  voiceLevel.value = 0;
  final err = voiceTestError;
  if (err != null) return VoiceHeard(error: err);
  final fake = voiceTestWords;
  if (fake != null) return VoiceHeard(words: fake);
  try {
    final r = await _voice.invokeMapMethod<String, dynamic>('listen');
    voiceLevel.value = 0;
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
