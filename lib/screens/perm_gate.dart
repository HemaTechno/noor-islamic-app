import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../icons.dart';
import '../notifications.dart';
import '../power.dart';
import '../theme.dart';

/// The gate: the adhan cannot work without these three, so they are asked for one at a time
/// with a reason, and the app does not open past this screen until all three are on.
class PermGate extends StatefulWidget {
  const PermGate({super.key, required this.t, required this.onDone});

  final AppTheme t;
  final VoidCallback onDone;

  @override
  State<PermGate> createState() => _PermGateState();
}

class _Step {
  const _Step(this.title, this.why, this.cta);
  final String title;
  final String why;
  final String cta;
}

const _steps = <_Step>[
  _Step(
    'إشعارات الموبايل',
    'من غيرها مفيش أذان ولا إقامة ولا إشعار للتلاوة، حتى لو الصوت نفسه شغال. '
        'دي أهم واحدة، وباقي التطبيق بيعتمد عليها.',
    'فعّل الإشعارات',
  ),
  _Step(
    'منبهات دقيقة',
    'أندرويد بيأخر الإشعارات العادية دقيقة أو دقيقتين عشان يوفّر البطارية. '
        'الإذن ده بيخلي الأذان يجي في نفس الدقيقة بالظبط.',
    'افتح إعدادات المنبهات',
  ),
  _Step(
    'الشغل في الخلفية',
    'عشان الأذان والتلاوة ما يتقطعوش لما الشاشة تقفل أو التطبيق يتقفل. '
        'على هواوي كمان خلّي «بصيرة» مسموح في البطارية › تشغيل التطبيقات في الخلفية.',
    'اسمح لبصيرة',
  ),
  // الرابعة مش شرط للدخول: التطبيق شغال من غيرها، بس شاشة الأذان ممكن ما تطلعش فوق
  // تطبيق تاني من غيرها. عشان كده ليها «بعدين» والتلاتة اللي قبلها هما الشرط.
  _Step(
    'الظهور فوق التطبيقات',
    'عشان شاشة الأذان تطلع فوق أي تطبيق تاني وقت الصلاة، حتى لو كنت بتعمل حاجة. '
        'هتفتحلك شاشة الإعدادات، فعّل «الظهور فوق التطبيقات» لبصيرة.',
    'افتح الإعدادات',
  ),
];

class _PermGateState extends State<PermGate> {
  List<bool?> _on = const [null, null, null, null];
  int _i = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final n = await Notify.notificationsAllowed();
    final e = await Notify.exactAllowed();
    final p = await powerUnrestricted();
    final o = await overlayAllowed();
    if (!mounted) return;
    final on = [n, e, p, o];
    // التلاتة الأولانيين هم الشرط؛ الرابعة بتتعرض لوحدها لو التلاتة تمام.
    final next = on.take(3).toList().indexOf(false);
    setState(() {
      _on = on;
      if (next >= 0) {
        _i = next;
      } else if (!o) {
        _i = 3;
      }
    });
    if (next < 0 && o) {
      // Everything is on: the gate has nothing left to hold.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDone();
      });
    }
  }

  Future<void> _fix() async {
    if (_busy) return;
    setState(() => _busy = true);
    HapticFeedback.selectionClick();
    try {
      switch (_i) {
        case 0:
          await Notify.askPermission();
        case 1:
          await Notify.askExact();
        case 2:
          await requestPowerExemption();
        default:
          await requestOverlay();
      }
    } catch (_) {}
    // The system dialog is gone by the time its future completes, but the settings screen
    // needs a beat before the new state reads back.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final step = _steps[_i];
    final done = _on.where((v) => v == true).length;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            Row(
              children: [
                for (var k = 0; k < _steps.length; k++)
                  Expanded(
                    child: Container(
                      height: 5,
                      margin: EdgeInsets.only(
                        left: k == _steps.length - 1 ? 0 : 8,
                      ),
                      decoration: BoxDecoration(
                        color: k <= _i ? t.gold : t.glassBorder,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'خطوة ${_ar(_i + 1)} من ${_ar(_steps.length)}  ·  مفتوح ${_ar(done)} من ${_ar(_steps.length)}',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        width: 62,
                        height: 62,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.gold.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: AppIcon(
                          _i == 0
                              ? 'bell'
                              : _i == 1
                                  ? 'clock'
                                  : _i == 2
                                      ? 'settings'
                                      : 'arrowUpRight',
                          size: 28,
                          color: t.gold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      step.title,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: t.text,
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      step.why,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: t.muted,
                        fontSize: 14.5,
                        height: 1.9,
                      ),
                    ),
                    const SizedBox(height: 22),
                    for (var k = 0; k < _steps.length; k++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Row(
                          children: [
                            AppIcon(
                              _on[k] == true ? 'check' : 'minus',
                              size: 12,
                              color: _on[k] == true ? t.gold : t.muted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _steps[k].title,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: _on[k] == true ? t.text : t.muted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),
                    Text(
                      'الصلاة والأذان والإقامة مش هيشتغلوا قبل التلاتة الأولانيين. '
                      'الأذكار والقرآن شغالين عادي من غير أي إذن. الرابعة بس عشان شاشة '
                      'الأذان تطلع فوق التطبيقات التانية.',
                      textAlign: TextAlign.right,
                      style: TextStyle(color: t.muted, fontSize: 12, height: 1.7),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // الخطوة الرابعة اختيارية: «بعدين» بيدخل التطبيق من غيرها.
            if (_i == 3)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onTap: _busy ? null : widget.onDone,
                  child: Text('بعدين — كمّل من غيرها',
                      style: TextStyle(color: t.muted, fontSize: 13)),
                ),
              ),
            GestureDetector(
              onTap: _busy ? null : _fix,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 17),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.gold,
                  borderRadius: BorderRadius.circular(19),
                ),
                child: Text(
                  _busy ? '...' : step.cta,
                  style: TextStyle(
                    color: t.bgTop,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _busy ? null : _load,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                alignment: Alignment.center,
                child: Text(
                  'فعّلته، جرّب تاني',
                  style: TextStyle(color: t.muted, fontSize: 13.5),
                ),
              ),
            ),
            // Room for the gesture bar: the retry line must not sit on the system edge.
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }
}

String _ar(int n) => String.fromCharCodes(
  n.toString().split('').map((d) => 0x0660 + int.parse(d)),
);
