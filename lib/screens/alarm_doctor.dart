import 'package:flutter/material.dart';

import '../alarm_doctor.dart';
import '../notifications.dart';
import '../icons.dart';
import '../util.dart';
import '../theme.dart';
import '../widgets.dart';

/// تشخيص الأذان — the one screen that answers "will the adhan actually fire on this phone?".
///
/// Everything on it is read back from the phone: whether exact alarms are allowed, whether the
/// battery exemption is on, which alarms the app actually put in the system and when they fire,
/// and whether the last adhan that fired did so with the app on screen, in the background, or
/// after it had been killed. The test button arms a real alarm two minutes out.
class AlarmDoctorScreen extends StatefulWidget {
  final AppTheme t;
  const AlarmDoctorScreen({super.key, required this.t});

  @override
  State<AlarmDoctorScreen> createState() => _AlarmDoctorScreenState();
}

class _AlarmDoctorScreenState extends State<AlarmDoctorScreen> {
  AlarmInfo? _info;
  int? _pending;
  bool _busy = false;
  String _said = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final i = await AlarmDoctor.state();
    final n = await Notify.pendingCount();
    if (!mounted) return;
    setState(() {
      _info = i;
      _pending = n;
    });
  }

  Future<void> _do(Future<void> Function() f, String said) async {
    setState(() {
      _busy = true;
      _said = said;
    });
    await f();
    // A permission screen is a separate app: give it a moment before reading the answer back.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  Widget _line(AppTheme t, String label, String value, {required bool ok}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ok ? t.primary : t.muted,
              ),
            ),
            const SizedBox(width: 8),
            Text(value, style: TextStyle(color: ok ? t.text : t.muted, fontSize: 12.5)),
            const Spacer(),
            Text(label, style: TextStyle(color: t.muted, fontSize: 12)),
          ],
        ),
      );

  String _clock(DateTime d) => ar('${_two(d.hour)}:${_two(d.minute)}');

  String _day(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final that = DateTime(d.year, d.month, d.day);
    final diff = that.difference(today).inDays;
    if (diff == 0) return 'النهاردة';
    if (diff == 1) return 'بكرة';
    return ar('${_two(d.day)}/${_two(d.month)}');
  }

  static const _prayerNames = {
    'fajr': 'الفجر',
    'dhuhr': 'الظهر',
    'asr': 'العصر',
    'maghrib': 'المغرب',
    'isha': 'العشاء',
    'test': 'تجربة',
  };

  String _stateWord(String s) => switch (s) {
        'foreground' => 'كان مفتوح على الشاشة',
        'background' => 'كان في الخلفية',
        'killed' => 'كان مقفول خالص',
        _ => 'مش معروف',
      };

  Widget _perm(AppTheme t, String title, String sub, bool ok, String fix, Future<void> Function() f) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: (ok ? t.gold : t.muted).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: AppIcon(ok ? 'check' : 'bell', size: 14, color: ok ? t.gold : t.muted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.text, fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(sub,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6)),
              ],
            ),
          ),
          if (!ok) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: _busy ? null : () => _do(f, fix),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                backgroundColor: t.gold.withValues(alpha: 0.12),
              ),
              child: Text('إصلاح',
                  style: TextStyle(color: t.gold, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
          ],
        ],
      ),
    );
  }

  /// The steps for the ROMs that freeze a background app whatever Android says.
  List<String> _autostartSteps(String brand) {
    final b = brand.toUpperCase();
    if (b.contains('HUAWEI') || b.contains('HONOR')) {
      return const [
        'الإعدادات ← البطارية ← تشغيل التطبيقات (App launch)',
        'دوّر على بصيرة وحوّلها لـ«إدارة يدوية»',
        'فعّل الثلاثة: التشغيل التلقائي، التشغيل الثانوي، والتشغيل في الخلفية',
      ];
    }
    if (b.contains('XIAOMI') || b.contains('REDMI') || b.contains('POCO')) {
      return const [
        'الإعدادات ← التطبيقات ← بصيرة ← التشغيل التلقائي (Autostart) وفعّله',
        'بطارية ← بدون قيود (No restrictions)',
        'من قائمة التطبيقات الأخيرة: اقفل بصيرة، وبعدين افتحه واقفل الشاشة من غير ما تقفله',
      ];
    }
    if (b.contains('OPPO') || b.contains('REALME') || b.contains('ONEPLUS')) {
      return const [
        'الإعدادات ← البطارية ← استهلاك البطارية في الخلفية ← بصيرة ← «مش مسموح بتقييده»',
        'الإعدادات ← التطبيقات ← بصيرة ← إدارة التشغيل التلقائي: فعّل كل حاجة',
      ];
    }
    if (b.contains('SAMSUNG')) {
      return const [
        'الإعدادات ← البطارية ← الحدود المفروضة على الخلفية: شيل بصيرة من القائمة',
        'الإعدادات ← التطبيقات ← بصيرة ← البطارية ← «بدون قيود»',
      ];
    }
    return const [
      'من إعدادات الموبايل: التطبيقات ← بصيرة ← البطارية ← بدون قيود',
      'لو الموبايل فيه «تشغيل تلقائي» فعّله لبصيرة',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final i = _info;
    return ColoredBox(
      color: t.bgTop,
      child: ListView(
        primary: false,
        padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 20, 40),
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.of(context).maybePop(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                  child: Text('رجوع',
                      style: TextStyle(
                          color: t.muted, fontSize: 13.5, decoration: TextDecoration.underline)),
                ),
              ),
              const Spacer(),
              Text('تشخيص الأذان',
                  style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'الشاشة دي بتقرأ من الموبايل نفسه، مش من التطبيق: هل المنبهات مسموحة بالدقيقة، وهل البطارية مستثناها، وإيه المنبهات المسجّلة فعلًا ووقتها.',
            textAlign: TextAlign.right,
            style: TextStyle(color: t.muted, fontSize: 12, height: 1.7),
          ),
          const SizedBox(height: 14),
          Section('الأذونات', icon: 'lock', t: t),
          Glass(
            t: t,
            child: i == null
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('بقرأ من الموبايل…',
                        textAlign: TextAlign.right, style: TextStyle(color: t.muted, fontSize: 12.5)),
                  )
                : Column(
                    children: [
                      _perm(
                        t,
                        'منبهات بالدقيقة',
                        'من غيرها أندرويد بيأخّر الأذان أو يلغيه لو الموبايل في وضع توفير البطارية.',
                        i.exact,
                        'بفتح شاشة السماح بالمنبهات الدقيقة',
                        AlarmDoctor.requestExact,
                      ),
                      _perm(
                        t,
                        'استثناء البطارية',
                        'دي اللي بتمنع هواوي وشاومي وأوبو من تجميد التطبيق وهو مقفول.',
                        i.battery,
                        'بفتح شاشة استثناء البطارية',
                        AlarmDoctor.requestBattery,
                      ),
                      _perm(
                        t,
                        'إشعارات الموبايل',
                        'الأذان بيتشالش على إشعار؛ من غير الإشعار مفيش صوت ومفيش شاشة.',
                        i.notif,
                        'بطلب إذن الإشعارات',
                        AlarmDoctor.requestNotifications,
                      ),
                      _perm(
                        t,
                        'الأذان على شاشة القفل',
                        'عشان الأذان يفتح الشاشة وقت الصلاة زي تطبيقات الصلاة.',
                        i.fullScreen,
                        'بفتح شاشة السماح بالشاشة الكاملة',
                        AlarmDoctor.requestFullScreen,
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          Section('المنبهات المسجّلة في النظام', icon: 'clock', t: t),
          Glass(
            t: t,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (i == null || i.armed.isEmpty)
                    Text('مفيش منبهات مسجّلة. اضغط «إعادة التسليح» تحت.',
                        textAlign: TextAlign.right,
                        style: TextStyle(color: t.muted, fontSize: 12.5))
                  else ...[
                    for (final a in i.armed.take(6))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Text(
                              a.mode == 'clock'
                                  ? 'منبه نظام'
                                  : a.mode == 'inexact'
                                      ? 'تقريبي'
                                      : 'دقيق',
                              style: TextStyle(
                                  color: a.mode == 'inexact' ? t.muted : t.gold,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600),
                            ),
                            const Spacer(),
                            Text(
                              '${_prayerNames[a.key] ?? a.key} · ${_day(a.at)} ${_clock(a.at)}',
                              style: TextStyle(color: t.text, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    if (i.nextSystemAlarm != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'النظام شايف أقرب منبه الساعة ${_clock(i.nextSystemAlarm!)} (${_day(i.nextSystemAlarm!)})',
                          textAlign: TextAlign.right,
                          style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Section('الإقامة والأذكار', icon: 'heart', t: t),
          Glass(
            t: t,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _line(
                    t,
                    'الإقامة الجاية',
                    i?.iqamaNext == null
                        ? 'مش مجدولة'
                        : '${_day(i!.iqamaNext!)} ${_clock(i.iqamaNext!)}',
                    ok: i?.iqamaNext != null,
                  ),
                  _line(
                    t,
                    'الأذكار الخفيفة (الأيس لاند)',
                    (i?.islandEveryMin ?? 0) == 0
                        ? 'مقفولة من الإعدادات'
                        : 'كل ${ar('${i!.islandEveryMin}')} دقيقة',
                    ok: (i?.islandEveryMin ?? 0) > 0,
                  ),
                  _line(
                    t,
                    'منبهات محجوزة في الموبايل',
                    _pending == null ? '—' : '${ar('$_pending')} منبه',
                    ok: (_pending ?? 0) > 0,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Section('آخر أذان ضرب', icon: 'bell', t: t),
          Glass(
            t: t,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Text(
                i?.last == null
                    ? 'لسه ما اتسجلش أذان من أول ما التطبيق ده اتنصب. جرّب الزر تحت وشوف السطر ده بيتغير ولا لأ.'
                    : '${_prayerNames[i!.last!.prayer] ?? i.last!.prayer} · ${_day(i.last!.at)} ${_clock(i.last!.at)}\nالتطبيق ${_stateWord(i.last!.state)}',
                textAlign: TextAlign.right,
                style: TextStyle(color: i?.last == null ? t.muted : t.text, fontSize: 12.5, height: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Section('جرّب بنفسك', icon: 'play', t: t),
          Glass(
            t: t,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '«جرّب أذان بعد دقيقتين» بيسجّل منبه حقيقي في النظام، بنفس الطريقة اللي بيشتغل بيها الأذان. اقفل التطبيق من قائمة التطبيقات الأخيرة واقفل الشاشة، وبعد دقيقتين ارجع للشاشة دي وشوف سطر «آخر أذان ضرب» بيقول إيه.',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.8),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Chip2('جرّب أذان بعد دقيقتين', t: t, on: true, onTap: () {
                        _do(() => AlarmDoctor.test(minutes: 2), 'اتسجّل منبه تجربة بعد دقيقتين');
                      }),
                      const SizedBox(width: 8),
                      Chip2('إعادة التسليح', t: t, onTap: () {
                        _do(AlarmDoctor.rearm, 'اتعاد تسليح منبهات الصلوات');
                      }),
                    ],
                  ),
                  if (_said.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(_said,
                        textAlign: TextAlign.right,
                        style: TextStyle(color: t.gold, fontSize: 11.5)),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Section('التشغيل التلقائي', icon: 'settings', t: t),
          Glass(
            t: t,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'لو الموبايل قفل التطبيق من نفسه، مفيش منبه هيوصل. الخطوات دي بتخلي النظام يسيب بصيرة تشتغل (${i?.brand ?? ''}):',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.8),
                  ),
                  const SizedBox(height: 8),
                  for (final s in _autostartSteps(i?.brand ?? ''))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text('• $s',
                          textAlign: TextAlign.right,
                          style: TextStyle(color: t.text, fontSize: 12, height: 1.7)),
                    ),
                  const SizedBox(height: 8),
                  Chip2('إعدادات التطبيق', t: t, onTap: () {
                    _do(AlarmDoctor.appSettings, 'بفتح إعدادات التطبيق');
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
