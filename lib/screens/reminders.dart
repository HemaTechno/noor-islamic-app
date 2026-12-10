import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../alarm_doctor.dart';
import '../notifications.dart';
import '../prayer.dart' show fmtTime;
import '../settings.dart';
import '../icons.dart';
import '../theme.dart';
import '../util.dart';
import '../widget_bridge.dart';
import '../widgets.dart';

/// المنبهات — every reminder the old app had, same rows and same ranges.
class RemindersScreen extends StatefulWidget {
  final AppTheme t;
  const RemindersScreen({super.key, required this.t});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  void commit(void Function(Settings s) f) {
    setState(() => f(SettingsStore.current));
    SettingsStore.save();
    // The rows used to save the setting and nothing else, so a reminder switched on here
    // never became a notification.
    Notify.replanSoon();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final r = SettingsStore.current.reminders;

    Widget timed(String key, String icon, String label, String sub) {
      final on = switch (key) {
        'morning' => r.morning.on,
        'evening' => r.evening.on,
        'sleep' => r.sleep.on,
        'kahf' => r.kahf.on,
        'khatma' => r.khatma.on,
        _ => r.wird.on,
      };
      final hour = switch (key) {
        'morning' => r.morning.hour,
        'evening' => r.evening.hour,
        'sleep' => r.sleep.hour,
        'kahf' => r.kahf.hour,
        'khatma' => r.khatma.hour,
        _ => r.wird.hour,
      };
      final minute = switch (key) {
        'morning' => r.morning.minute,
        'evening' => r.evening.minute,
        'sleep' => r.sleep.minute,
        'kahf' => r.kahf.minute,
        'khatma' => r.khatma.minute,
        _ => r.wird.minute,
      };
      void setOn(bool v) => commit((s) {
            switch (key) {
              case 'morning':
                s.reminders.morning.on = v;
              case 'evening':
                s.reminders.evening.on = v;
              case 'sleep':
                s.reminders.sleep.on = v;
              case 'kahf':
                s.reminders.kahf.on = v;
              case 'khatma':
                s.reminders.khatma.on = v;
              default:
                s.reminders.wird.on = v;
            }
          });
      void setHour(int v) => commit((s) {
            switch (key) {
              case 'morning':
                s.reminders.morning.hour = v;
              case 'evening':
                s.reminders.evening.hour = v;
              case 'sleep':
                s.reminders.sleep.hour = v;
              case 'kahf':
                s.reminders.kahf.hour = v;
              case 'khatma':
                s.reminders.khatma.hour = v;
              default:
                s.reminders.wird.hour = v;
            }
          });
      void setMin(int v) => commit((s) {
            switch (key) {
              case 'morning':
                s.reminders.morning.minute = v;
              case 'evening':
                s.reminders.evening.minute = v;
              case 'sleep':
                s.reminders.sleep.minute = v;
              case 'kahf':
                s.reminders.kahf.minute = v;
              case 'khatma':
                s.reminders.khatma.minute = v;
              default:
                s.reminders.wird.minute = v;
            }
          });
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Glass(
          t: t,
          child: Column(
            children: [
              ToggleRow(t: t, label: label, sub: sub, icon: icon, value: on, onChange: setOn),
              if (on) ...[
                AppStepper(t: t, label: 'الساعة', value: hour, min: 0, max: 23, onChange: setHour,
                    fmt: (v) => fmtHM(v, minute)),
                AppStepper(t: t, label: 'الدقيقة', value: minute, min: 0, max: 55, step: 5, onChange: setMin,
                    fmt: (v) => ar(pad2(v))),
              ],
            ],
          ),
        ),
      );
    }

    return ListView(
      primary: false,
      padding: EdgeInsets.fromLTRB(20, topPad(context) + 40, 20, 150),
      children: [
        AppTitle('المنبهات', icon: 'bell', t: t),
        _AlarmStatus(t: t),
        Section('الصلاة على النبي ﷺ', icon: 'sparkles', t: t),
        Glass(
          t: t,
          child: Column(
            children: [
              ToggleRow(
                t: t,
                label: 'تذكير بالصلاة على النبي',
                icon: 'sparkles',
                value: r.salawat.on,
                onChange: (v) => commit((s) => s.reminders.salawat.on = v),
              ),
              if (r.salawat.on) ...[
                AppStepper(t: t, label: 'كل (دقيقة)', value: r.salawat.everyMin, min: 15, max: 360, step: 15,
                    onChange: (v) => commit((s) => s.reminders.salawat.everyMin = v)),
                AppStepper(t: t, label: 'من الساعة', value: r.salawat.from, min: 0, max: 23,
                    onChange: (v) => commit((s) => s.reminders.salawat.from = v), fmt: (v) => fmtHM(v, 0)),
                AppStepper(t: t, label: 'إلى الساعة', value: r.salawat.to, min: 0, max: 23,
                    onChange: (v) => commit((s) => s.reminders.salawat.to = v), fmt: (v) => fmtHM(v, 0)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Glass(
          t: t,
          child: Column(
            children: [
              ToggleRow(
                t: t,
                label: 'تذكير بالاستغفار والذكر',
                icon: 'heart',
                value: r.istighfar.on,
                onChange: (v) => commit((s) => s.reminders.istighfar.on = v),
              ),
              if (r.istighfar.on)
                AppStepper(t: t, label: 'كل (دقيقة)', value: r.istighfar.everyMin, min: 30, max: 480, step: 30,
                    onChange: (v) => commit((s) => s.reminders.istighfar.everyMin = v)),
            ],
          ),
        ),
        Section('الأذكار والقرآن', icon: 'book', t: t),
        timed('morning', 'sunrise', 'أذكار الصباح', 'كل يوم'),
        timed('evening', 'sunset', 'أذكار المساء', 'كل يوم'),
        timed('sleep', 'moon', 'أذكار النوم', 'كل يوم'),
        timed('khatma', 'book', 'الورد اليومي من القرآن', 'كل يوم'),
        timed('kahf', 'mosque', 'سورة الكهف', 'كل يوم جمعة'),
        timed('wird', 'heart', 'ورد البصيرة اليومي', 'كل يوم'),
        Section('السنن', icon: 'leaf', t: t),
        Glass(
          t: t,
          child: ToggleRow(
            t: t,
            label: 'صيام الاثنين والخميس',
            icon: 'leaf',
            value: r.sunnahFast,
            onChange: (v) => commit((s) => s.reminders.sunnahFast = v),
          ),
        ),
      ],
    );
  }
}


/// حالة المنبهات على الموبايل نفسه، مش على اللي التطبيق نيته يعمله.
///
/// كان كل اللي في الشاشة مفاتيح ومواعيد، ومفيش حاجة بتقول إن المنبه اتسجّل فعلاً في
/// نظام الموبايل ولا لأ — فلما الأذان ما كانش بييجي، كان مستحيل يتعرف السبب من التطبيق.
class _AlarmStatus extends StatefulWidget {
  final AppTheme t;
  const _AlarmStatus({required this.t});

  @override
  State<_AlarmStatus> createState() => _AlarmStatusState();
}

class _AlarmStatusState extends State<_AlarmStatus> {
  AlarmInfo? _info;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final i = await AlarmDoctor.state();
      if (mounted) setState(() => _info = i);
    } catch (_) {}
  }

  Future<void> _fix() async {
    setState(() => _busy = true);
    HapticFeedback.selectionClick();
    try {
      await Notify.replan();
      await refreshAlarmPlan();
      if (!await Notify.notificationsAllowed()) await Notify.askPermission();
      if (!await Notify.exactAllowed()) await Notify.askExact();
    } catch (_) {}
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final i = _info;
    final armed = i?.armed.length ?? 0;
    final next = (i != null && i.armed.isNotEmpty) ? i.armed.first.at : null;
    final bad = i != null && (armed == 0 || !i.notif || !i.exact);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Glass(
        t: t,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppIcon('bell', size: 18, color: bad ? t.gold : t.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    i == null
                        ? 'بنتأكد من المنبهات…'
                        : armed == 0
                            ? 'مفيش ولا منبه مسجّل في الموبايل'
                            : 'مسجّل في الموبايل: ${ar('$armed')} منبه',
                    style: TextStyle(
                        color: bad ? t.gold : t.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              i == null
                  ? ''
                  : next == null
                      ? 'اضغط «صلّح المنبهات» عشان يتسجّلوا من جديد.'
                      : 'أقرب واحد: ${fmtTime(next)}'
                          '${i.notif ? '' : ' · الإشعارات مقفولة للتطبيق'}'
                          '${i.exact ? '' : ' · إذن المنبهات الدقيقة مش مفتوح'}',
              style: TextStyle(color: t.muted, fontSize: 12, height: 1.6),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _busy ? null : _fix,
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: t.gold.withValues(alpha: 0.45)),
                ),
                child: Text(_busy ? 'بيصلّح…' : 'صلّح المنبهات',
                    style: TextStyle(
                        color: t.gold, fontSize: 13.5, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
