import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'icons.dart';
import 'theme.dart';
import 'voice.dart';

/// مساعد بصيرة الصوتي: «يا بصيرة».
///
/// بيسمع، بينوّر وهو بيسمع، بيفهم مجموعة أوامر ثابتة (شغالة أوفلاين لأنها مجرد نص بنطابقه)،
/// وبيرد بصوت النظام العربي. مفيش أي صوت بيطلع من التليفون في المسار الأوفلاين.
const _assistant = MethodChannel('com.hematechno.baseera/assistant');

Future<bool> assistantSay(String text) async {
  try {
    final ok = await _assistant.invokeMethod<bool>('speak', {'text': text});
    return ok ?? false;
  } catch (_) {
    return false;
  }
}

const _wake = MethodChannel('com.hematechno.baseera/wake');

Future<void> wakeSet(bool on) async {
  try {
    await _wake.invokeMethod(on ? 'on' : 'off');
  } catch (_) {}
}

Future<String> wakeStatus() async {
  try {
    return await _wake.invokeMethod<String>('status') ?? '';
  } catch (_) {
    return '';
  }
}

Future<bool> wakeIsOn() async {
  try {
    return await _wake.invokeMethod<bool>('isOn') ?? false;
  } catch (_) {
    return false;
  }
}

Future<String> wakeReply() async {
  try {
    return await _wake.invokeMethod<String>('reply') ?? 'أيوه يا هيما';
  } catch (_) {
    return 'أيوه يا هيما';
  }
}

Future<void> wakeSetReply(String text) async {
  try {
    await _wake.invokeMethod('setReply', {'text': text});
  } catch (_) {}
}

/// بيسجّل ٣ ثواني ويحفظ البصمة. بيرجع false لو المايك مش متاح.
Future<bool> voiceEnroll() async {
  try {
    final r = await _wake.invokeMethod<int>('enroll');
    return (r ?? -1) > 0;
  } catch (_) {
    return false;
  }
}

/// بيسجّل تاني ويقارن بالبصمة المحفوظة. -1 لو مفيش بصمة أو المايك مش متاح.
Future<int> voiceTest() async {
  try {
    return await _wake.invokeMethod<int>('testVoice') ?? -1;
  } catch (_) {
    return -1;
  }
}

Future<bool> voiceHasPrint() async {
  try {
    return await _wake.invokeMethod<bool>('hasPrint') ?? false;
  } catch (_) {
    return false;
  }
}

Future<String> assistantIqama() async {
  try {
    return await _assistant.invokeMethod<String>('iqama') ?? '';
  } catch (_) {
    return '';
  }
}

Future<String> assistantClock() async {
  try {
    return await _assistant.invokeMethod<String>('clock') ?? '';
  } catch (_) {
    return '';
  }
}

/// الأمر اللي المساعد فهمه من الكلام.
enum AssistantAct { openMushaf, playSurah, iqama, clock, adhan, unknown }

class AssistantCommand {
  final AssistantAct act;
  final int? surah;
  const AssistantCommand(this.act, {this.surah});
}

const _surahNames = <String, int>{
  'الفاتحة': 1, 'البقرة': 2, 'آل عمران': 3, 'النساء': 4, 'المائدة': 5, 'الأنعام': 6,
  'الأعراف': 7, 'الأنفال': 8, 'التوبة': 9, 'يونس': 10, 'هود': 11, 'يوسف': 12,
  'الرعد': 13, 'إبراهيم': 14, 'الحجر': 15, 'النحل': 16, 'الإسراء': 17, 'الكهف': 18,
  'مريم': 19, 'طه': 20, 'الأنبياء': 21, 'الحج': 22, 'المؤمنون': 23, 'النور': 24,
  'الفرقان': 25, 'الشعراء': 26, 'النمل': 27, 'القصص': 28, 'العنكبوت': 29, 'الروم': 30,
  'لقمان': 31, 'السجدة': 32, 'الأحزاب': 33, 'سبأ': 34, 'فاطر': 35, 'يس': 36,
  'الصافات': 37, 'ص': 38, 'الزمر': 39, 'غافر': 40, 'فصلت': 41, 'الشورى': 42,
  'الزخرف': 43, 'الدخان': 44, 'الجاثية': 45, 'الأحقاف': 46, 'محمد': 47, 'الفتح': 48,
  'الحجرات': 49, 'ق': 50, 'الذاريات': 51, 'الطور': 52, 'النجم': 53, 'القمر': 54,
  'الرحمن': 55, 'الواقعة': 56, 'الحديد': 57, 'المجادلة': 58, 'الحشر': 59, 'الممتحنة': 60,
  'الصف': 61, 'الجمعة': 62, 'المنافقون': 63, 'التغابن': 64, 'الطلاق': 65, 'التحريم': 66,
  'الملك': 67, 'القلم': 68, 'الحاقة': 69, 'المعارج': 70, 'نوح': 71, 'الجن': 72,
  'المزمل': 73, 'المدثر': 74, 'القيامة': 75, 'الإنسان': 76, 'المرسلات': 77, 'النبأ': 78,
  'النازعات': 79, 'عبس': 80, 'التكوير': 81, 'الانفطار': 82, 'المطففين': 83, 'الانشقاق': 84,
  'البروج': 85, 'الطارق': 86, 'الأعلى': 87, 'الغاشية': 88, 'الفجر': 89, 'البلد': 90,
  'الشمس': 91, 'الليل': 92, 'الضحى': 93, 'الشرح': 94, 'التين': 95, 'العلق': 96,
  'القدر': 97, 'البينة': 98, 'الزلزلة': 99, 'العاديات': 100, 'القارعة': 101, 'التكاثر': 102,
  'العصر': 103, 'الهمزة': 104, 'الفيل': 105, 'قريش': 106, 'الماعون': 107, 'الكوثر': 108,
  'الكافرون': 109, 'النصر': 110, 'المسد': 111, 'الإخلاص': 112, 'الفلق': 113, 'الناس': 114,
};

/// مطابقة الأوامر: نص واحد من اللي المايك سمعه → أمر.
/// ترتيب الفحص مقصود: «سورة كذا» قبل «المصحف»، و«الإقامة» قبل أي حاجة فيها «الصلاة».
AssistantCommand parseAssistant(String said) {
  var s = said.trim();
  for (final w in ['يا بصيرة', 'يابصيرة', 'بصيرة']) {
    if (s.startsWith(w)) s = s.substring(w.length).trim();
  }
  if (s.isEmpty) return const AssistantCommand(AssistantAct.unknown);

  // سورة بالاسم
  for (final e in _surahNames.entries) {
    if (s.contains('سورة ${e.key}') || s.contains('سوره ${e.key}')) {
      return AssistantCommand(AssistantAct.playSurah, surah: e.value);
    }
  }
  if (s.contains('المصحف') || s.contains('القرآن') || s.contains('القران')) {
    return const AssistantCommand(AssistantAct.openMushaf);
  }
  if (s.contains('الإقامة') || s.contains('الاقامة') || s.contains('إقامة')) {
    return const AssistantCommand(AssistantAct.iqama);
  }
  if (s.contains('الأذان') || s.contains('الاذان')) {
    return const AssistantCommand(AssistantAct.adhan);
  }
  if (s.contains('الساعة') || s.contains('الوقت') || s.contains('كام')) {
    return const AssistantCommand(AssistantAct.clock);
  }
  return const AssistantCommand(AssistantAct.unknown);
}

/// شاشة المساعد: كورة بتنوّر مع الصوت، والكلام اللي بيسمعه، والرد.
Future<void> openAssistant(
  BuildContext context, {
  required AppTheme t,
  void Function(AssistantCommand)? onCommand,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AssistantSheet(t: t, onCommand: onCommand),
  );
}

class AssistantSheet extends StatefulWidget {
  final AppTheme t;
  final void Function(AssistantCommand)? onCommand;
  const AssistantSheet({super.key, required this.t, this.onCommand});

  @override
  State<AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<AssistantSheet> {
  bool _busy = true;
  String? _error;
  String _reply = '';
  String _heard = '';

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    try {
      _assistant.invokeMethod('stop');
    } catch (_) {}
    super.dispose();
  }

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
      _reply = '';
      _heard = '';
    });
    final h = await listenOnce();
    if (!mounted) return;
    if (h.error != null) {
      setState(() {
        _busy = false;
        _error = h.error;
      });
      return;
    }
    final said = (h.words ?? '').trim();
    setState(() => _heard = said);
    final cmd = parseAssistant(said);
    String reply;
    switch (cmd.act) {
      case AssistantAct.iqama:
        reply = await assistantIqama();
        break;
      case AssistantAct.clock:
        reply = 'الساعة ${await assistantClock()}';
        break;
      case AssistantAct.openMushaf:
        reply = 'تمام، فتحت المصحف';
        break;
      case AssistantAct.playSurah:
        reply = 'تمام، بشغّل السورة';
        break;
      case AssistantAct.adhan:
        reply = 'تمام';
        break;
      case AssistantAct.unknown:
        reply = said.isEmpty ? 'مسمعتكش' : 'مش فاهم "$said"';
        break;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _reply = reply;
    });
    await assistantSay(reply);
    if (cmd.act != AssistantAct.unknown && cmd.act != AssistantAct.clock) {
      widget.onCommand?.call(cmd);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Container(
      decoration: BoxDecoration(
        color: t.bgTop,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: t.glassBorder),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: t.muted.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 18),
          // الكورة: بتكبر وتنوّر مع الصوت
          ValueListenableBuilder<double>(
            valueListenable: voiceLevel,
            builder: (_, lvl, __) {
              final s = _busy ? 0.72 + lvl * 0.28 : 0.72;
              return Container(
                width: 132 * s,
                height: 132 * s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      t.gold.withValues(alpha: _busy ? 0.55 + lvl * 0.35 : 0.25),
                      t.gold.withValues(alpha: 0.06),
                    ],
                  ),
                  border: Border.all(
                    color: t.gold.withValues(alpha: _busy ? 0.9 : 0.35),
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: AppIcon('mic', size: 34, color: t.gold),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            'يا بصيرة',
            style: TextStyle(color: t.gold, fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          ValueListenableBuilder<String>(
            valueListenable: voiceLiveWords,
            builder: (_, live, __) {
              final shown = _heard.isNotEmpty ? _heard : live;
              return Text(
                _busy ? (shown.isEmpty ? 'بسمعك…' : shown) : (_reply.isEmpty ? ' ' : _reply),
                textAlign: TextAlign.center,
                style: TextStyle(color: t.text, fontSize: 15, height: 1.6),
              );
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error == 'no_pack'
                  ? 'مش لاقي حزمة العربي أوفلاين، وجرّبت أونلاين كمان. نزّلها من إعدادات الصوت.'
                  : 'مسمعتش حاجة، جرّب تاني.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.6),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_busy)
                Text('قول «يا بصيرة» وبعدها أمرك',
                    style: TextStyle(color: t.muted, fontSize: 12.5))
              else
                TextButton(
                  onPressed: _run,
                  child: Text('جرّب تاني', style: TextStyle(color: t.gold)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
