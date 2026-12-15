import 'package:flutter/material.dart';

import 'icons.dart';
import 'theme.dart';
import 'voice.dart';

/// شاشة المايك المشتركة: المصحف بيستخدمها للتنقّل، والتلاوة بتستخدمها لتشغيل سورة.
/// بتفتح وهي بتسمع، وبتقفل بنفسها لما تفهم الكلام. لو مسمعتش أو مفهمتش، بتفضل
/// مفتوحة بتقول السبب وزرار «جرّب تاني» — عشان ميرجعش يدوس على المايك من الأول.
Future<T?> askVoice<T>(
  BuildContext context, {
  required AppTheme t,
  required T? Function(String said) parse,
  String hint = 'سورة الكهف · صفحة ٢٩٣ · الجزء ١٠',
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => VoiceSheet<T>(t: t, parse: parse, hint: hint),
  );
}

/// شاشة المايك: بتفتح وهي بتسمع، وبتقفل بنفسها لما تفهم الكلام وتوديه المصحف.
/// لو مسمعتش أو مفهمتش، بتفضل مفتوحة بقول السبب وزرار «جرّب تاني» — عشان ميرجعش
/// يدوس على المايك من الأول كل مرة.
class VoiceSheet<T> extends StatefulWidget {
  final AppTheme t;
  final T? Function(String said) parse;
  final String hint;
  const VoiceSheet({super.key, required this.t, required this.parse, required this.hint});

  @override
  State<VoiceSheet<T>> createState() => _VoiceSheetState<T>();
}

class _VoiceSheetState<T> extends State<VoiceSheet<T>> {
  bool _busy = true;
  String? _error;
  String? _heard;
  final _typed = TextEditingController();
  bool _typing = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  /// لو المايك مش شغال على التليفون، يكتب الأمر بإيده ويوصل لنفس النتيجة.
  /// ده مش بديل عن التعرّف، بس بيخلي الشاشة مفيدة بدل ما تفضل ميتة.
  void _submitTyped(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    final target = widget.parse(text);
    if (target == null) {
      setState(() {
        _heard = text;
        _error = 'understood';
      });
      return;
    }
    Navigator.of(context).pop(target);
  }

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
      _heard = null;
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
    final target = widget.parse(h.words ?? '');
    if (target == null) {
      setState(() {
        _busy = false;
        _heard = h.words;
        _error = 'understood';
      });
      return;
    }
    Navigator.of(context).pop(target);
  }

  String get _message {
    switch (_error) {
      case 'permission':
        return 'محتاج إذن المايك. دوس «جرّب تاني» وهيطلبه منك.';
      case 'no_pack':
        return 'مش لاقي حزمة العربي أوفلاين، وجرّبت أونلاين كمان ومسِمعتنيش.\nلو النت شغال: نزّل حزمة العربي من إعدادات الصوت، أو جرّب تاني.\n(كود: no_pack)';
      case 'nothing':
        return 'مسمعتش حاجة. قرّب المايك وجرّب تاني.';
      case 'unavailable':
        return 'التعرّف على الكلام مش متاح على التليفون ده.\n(كود: unavailable)';
      case 'no_offline':
        return 'مفيش تعرّف كلام أوفلاين على التليفون ده، والتطبيق مش بيرفع صوتك لأي سيرفر.\n'
            'اكتب الأمر تحت بدل ما تقوله.';
      case 'busy':
        return 'المايك مشغول. جرّب تاني بعد لحظة.';
      case 'understood':
        return 'مفهمتش${_heard == null || _heard!.isEmpty ? '' : ' «$_heard»'}.';
      case null:
        return 'بسمعك…';
      default:
        return 'حصلت مشكلة في المايك. جرّب تاني.\n(كود: $_error)';
    }
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
        decoration: BoxDecoration(
          color: t.tabBg,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: t.glassBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                  color: t.muted.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            // المايك بيتنفّس مع الصوت، والكلام اللي بيسمعه بيظهر تحته في نفس اللحظة.
            Center(
              child: ValueListenableBuilder<double>(
                valueListenable: voiceLevel,
                builder: (_, lvl, __) => Container(
                  width: 84 + (_busy ? lvl * 12 : 0),
                  height: 84 + (_busy ? lvl * 12 : 0),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: t.gold.withValues(alpha: _busy ? 0.16 : 0.09),
                    border: Border.all(color: t.gold.withValues(alpha: 0.55), width: 1.2),
                  ),
                  child: AppIcon('mic', size: 34, color: t.gold),
                ),
              ),
            ),
            const SizedBox(height: 14),
            ValueListenableBuilder<String>(
              valueListenable: voiceLiveWords,
              builder: (_, live, __) => Text(
                _busy && live.isNotEmpty ? live : _message,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                    fontFamily: _busy && live.isNotEmpty ? 'Amiri' : null,
                    color: t.text,
                    fontSize: _busy && live.isNotEmpty ? 19 : 15,
                    height: 1.7,
                    fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(height: 6),
            Text(widget.hint,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.6)),
            const SizedBox(height: 10),
            if (_typing)
              Container(
                decoration: BoxDecoration(
                  color: t.glass,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.glassBorder),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextField(
                  controller: _typed,
                  autofocus: true,
                  textAlign: TextAlign.right,
                  textInputAction: TextInputAction.go,
                  style: TextStyle(color: t.text, fontSize: 14),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'اكتب اسم السورة أو رقم الصفحة',
                    hintStyle: TextStyle(color: t.muted, fontSize: 13),
                  ),
                  onSubmitted: _submitTyped,
                ),
              )
            else
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _typing = true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('المايك مش شغال؟ اكتب الأمر بدل ما تقوله',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: t.gold, fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
              ),
            if (!_busy) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  if (_error == 'no_pack')
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            openVoiceSettings();
                            Navigator.of(context).pop();
                          },
                          child: Container(
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: t.glassBorder),
                            ),
                            child: Text('إعدادات الصوت',
                                style: TextStyle(
                                    color: t.text,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _run,
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.gold.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: t.gold.withValues(alpha: 0.5)),
                        ),
                        child: Text('جرّب تاني',
                            style: TextStyle(
                                color: t.gold,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
