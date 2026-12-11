import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio.dart';
import '../icons.dart';
import '../motion.dart';
import '../settings.dart';
import '../theme.dart';
import '../reminders_plan.dart';
import '../util.dart';
import '../widgets.dart';

const _steps = [5, 10, 15, 30, 45, 60, 90, 120, 180, 240];

/// ذكر صوتي — the owner's own short recordings, each with its own repeat interval.
class DhikrAudioView extends StatefulWidget {
  final AppTheme t;
  const DhikrAudioView({super.key, required this.t});

  @override
  State<DhikrAudioView> createState() => _DhikrAudioViewState();
}

class _DhikrAudioViewState extends State<DhikrAudioView> {
  void patch(String id, void Function(DhikrAudioItem x) f) {
    HapticFeedback.selectionClick();
    setState(() {
      final list = SettingsStore.current.dhikrAudio;
      var it = list.where((e) => e.id == id).toList();
      if (it.isEmpty) {
        final fresh = DhikrAudioItem(id: id, on: false, everyMin: 60, loud: false);
        list.add(fresh);
        f(fresh);
      } else {
        f(it.first);
      }
    });
    SettingsStore.save();
    // المفتاح لوحده مش كفاية: لازم الخطة تتسلّح من جديد عشان المقطع يشتغل فعلًا.
    armReminders();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final items = SettingsStore.current.dhikrAudio;
    final armedCount = buildReminderPlan().where((e) => '${e['id']}'.startsWith('dhikr_')).length;

    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 150),
      child: Column(
        children: [
          Glass(
            t: t,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                AppIcon('volume', size: 20, color: t.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'أصوات ذكر قصيرة بتتسمع من غير إنترنت. اختار كل ذكر وكل قد إيه يتكرر، وخليه صامت لو مش عايز صوت.',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.6),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // «متسلّح» بصدق: عدد التذكيرات اللي اتجدولت فعلًا في النظام دلوقتي.
          Glass(
            t: t,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                AppIcon('check', size: 16, color: t.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    armedCount == 0
                        ? 'مفيش ذكر شغال دلوقتي — شغّل واحد من تحت.'
                        : 'شغال ومتسلّح في النظام: $armedCount ذكر',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.gold, fontSize: 12.5, height: 1.6),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final c in dhikrClips) _card(t, items, c['id']!, c['text']!, c['clip']!),
        ],
      ),
    );
  }

  Widget _card(AppTheme t, List<DhikrAudioItem> items, String id, String text, String clip) {
    final it = items.where((e) => e.id == id).firstOrNull ??
        DhikrAudioItem(id: id, on: false, everyMin: 60, loud: false);
    final stepIdx = _steps.indexOf(it.everyMin) >= 0
        ? _steps.indexOf(it.everyMin)
        : _steps.indexWhere((v) => v >= it.everyMin).clamp(0, _steps.length - 1);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Glass(
        t: t,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        color: it.on ? Color.alphaBlend(t.primary.withValues(alpha: 0.10), t.card) : null,
        child: Column(
          children: [
            Row(
              children: [
                InkSwitch(
                  value: it.on,
                  color: t.primary,
                  track: t.text.withValues(alpha: 0.14),
                  onChange: (v) => patch(id, (x) {
                    x.on = v;
                    if (v) x.loud = true;
                  }),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(text,
                      textAlign: TextAlign.right,
                      style: TextStyle(color: t.text, fontSize: 16, height: 1.5)),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    Audio.playDhikr(clip);
                  },
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: t.glass,
                          border: Border.all(color: t.glassBorder),
                        ),
                        child: Center(child: AppIcon('volume', size: 17, color: t.gold)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (it.on) ...[
              const SizedBox(height: 12),
              Container(height: 1, color: t.glassBorder),
              const SizedBox(height: 10),
              Row(
                children: [
                  _stepBtn(t, 'minus', () => patch(id, (x) => x.everyMin = _steps[(stepIdx - 1).clamp(0, _steps.length - 1)])),
                  Expanded(
                    child: Text('كل ${ar(it.everyMin)} دقيقة',
                        textAlign: TextAlign.center, style: TextStyle(color: t.gold, fontSize: 14)),
                  ),
                  _stepBtn(t, 'plus', () => patch(id, (x) => x.everyMin = _steps[(stepIdx + 1).clamp(0, _steps.length - 1)])),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  InkSwitch(
                    value: it.loud,
                    color: t.gold,
                    track: t.text.withValues(alpha: 0.14),
                    onChange: (v) => patch(id, (x) => x.loud = v),
                  ),
                  const SizedBox(width: 10),
                  Text('صوت عالي', style: TextStyle(color: t.muted, fontSize: 13)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stepBtn(AppTheme t, String icon, VoidCallback tap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.glass,
                border: Border.all(color: t.glassBorder),
              ),
              child: Center(child: AppIcon(icon, size: 16, color: t.text)),
            ),
          ),
        ),
      );
}
