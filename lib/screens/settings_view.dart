import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:flutter/services.dart';

import '../audio.dart';
import '../icons.dart';
import 'prayer.dart' show homeShapes;
import '../prayer.dart' hide fardKeys;
import '../settings.dart';
import '../theme.dart';
import '../widget_bridge.dart';
import '../backup.dart';
import '../util.dart';
import '../widgets.dart';

const _tabs = <({String id, String label, String icon})>[
  (id: 'look', label: 'المظهر', icon: 'palette'),
  (id: 'widget', label: 'الويدجت', icon: 'grid'),
  (id: 'alerts', label: 'الأذان', icon: 'volume'),
  (id: 'times', label: 'المواقيت', icon: 'clock'),
  (id: 'more', label: 'معلومات', icon: 'info'),
];

const _adhans = <({String id, String label})>[
  (id: 'adhan_9', label: 'أذان ١'),
  (id: 'adhan_8', label: 'أذان ٢'),
  (id: 'adhan_10', label: 'أذان ٣'),
  (id: 'none', label: 'بدون صوت'),
];

const _appVersion = '0.6.0';
const _appBuild = '250';

/// الإعدادات — المظهر، الأذان، حساب المواقيت، ومعلومات التطبيق.
class SettingsView extends StatefulWidget {
  final AppTheme t;
  const SettingsView({super.key, required this.t});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  String _tab = 'look';

  void _commit(void Function(Settings s) f) {
    HapticFeedback.selectionClick();
    setState(() => f(SettingsStore.current));
    SettingsStore.save();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Stack(
      children: [
        SingleChildScrollView(
          primary: false,
          padding: EdgeInsets.fromLTRB(20, topPad(context) + ds.bar + 34, 20, 150),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('الإعدادات',
                      style: TextStyle(color: t.text, fontSize: 26, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 10),
                  AppIcon('settings', size: 22, color: t.gold),
                ],
              ),
              const SizedBox(height: 16),
              ...switch (_tab) {
                'alerts' => _alerts(t),
                'widget' => _widget(t),
                'times' => _times(t),
                'more' => _more(t),
                _ => _look(t),
              },
            ],
          ),
        ),
        Sidebar(items: _tabs, value: _tab, onChange: (v) => setState(() => _tab = v), t: t),
      ],
    );
  }

  // ── المظهر ────────────────────────────────────────────────────────────────
  List<Widget> _look(AppTheme t) {
    final st = SettingsStore.current;
    return [
      Section('المظهر', icon: 'palette', t: t),
      Glass(
        t: t,
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (final th in themes)
              GestureDetector(
                onTap: () => _commit((s) => s.theme = th.id),
                child: Container(
                  width: 86,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: st.theme == th.id ? t.text : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          height: 46,
                          child: Stack(
                            children: [
                              Container(color: th.bgMid),
                              Container(height: 14, color: th.bgTop),
                              Positioned(
                                top: 18,
                                left: 8,
                                right: 8,
                                child: Container(
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: th.card,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 31,
                                left: 8,
                                child: Container(
                                  width: 26,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: th.primary,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 31,
                                right: 8,
                                child: Container(
                                  width: 12,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: th.gold,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: Container(height: 8, color: th.tabBg),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(th.name,
                          style: TextStyle(color: t.text, fontSize: 11.5),
                          maxLines: 1,
                          overflow: TextOverflow.visible,
                          softWrap: false),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      Section('شكل الشاشة الرئيسية', icon: 'grid', t: t),
      Glass(
        t: t,
        child: Column(
          children: [
            for (final sh in homeShapes) _radioRow(t, st.homeShape == sh.id, sh.name, sh.sub,
                () => _commit((s) => s.homeShape = sh.id)),
            Text(
              'الشكل بيتغيّر على طول، واللون اللي فوق بيفضل زي ما هو. الاختيار بيتحفظ مع باقي إعداداتك.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12, height: 1.7),
            ),
          ],
        ),
      ),
    ];
  }

  // ── الأذان ────────────────────────────────────────────────────────────────
  List<Widget> _alerts(AppTheme t) {
    final st = SettingsStore.current;
    return [
      Section('التنبيهات والأذان', icon: 'volume', t: t),
      Glass(
        t: t,
        child: Column(
          children: [
            ToggleRow(label: 'تنبيهات الأذان', value: st.alertsOn, t: t,
                onChange: (v) => _commit((s) => s.alertsOn = v)),
            ToggleRow(label: 'عدّاد الصلاة القادمة في الإشعارات', value: st.statusNotif, t: t,
                onChange: (v) => _commit((s) => s.statusNotif = v)),
            ToggleRow(label: 'تذكير كل ٥ دقائق لحد ما تسجّل الصلاة', value: st.nudge, t: t,
                onChange: (v) => _commit((s) => s.nudge = v)),
            ToggleRow(label: 'الأذان يعدّي وضع عدم الإزعاج', value: st.dndBypass, t: t,
                onChange: (v) => _commit((s) => s.dndBypass = v)),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'ده بيسمح لإشعار الأذان بس إنه يعدّي. التطبيق مش بيغيّر وضع عدم الإزعاج ولا صوت الموبايل.',
                textAlign: TextAlign.right,
                style: TextStyle(color: t.muted, fontSize: 11, height: 1.6),
              ),
            ),
            ToggleRow(label: 'قفل الشاشة عند دخول الوقت', value: st.lock, t: t,
                onChange: (v) => _commit((s) => s.lock = v)),
            if (st.lock)
              AppStepper(
                label: 'يقفل لوحده بعد (دقيقة)',
                value: st.lockMin,
                min: 1,
                max: 60,
                step: 1,
                t: t,
                onChange: (v) => _commit((s) => s.lockMin = v),
              ),
          ],
        ),
      ),
      Section('صوت الأذان', icon: 'volume', t: t),
      Glass(
        t: t,
        child: Column(
          children: [
            _label(t, 'أذان الفجر'),
            _soundChips(t, ['fajr']),
            _label(t, 'أذان باقي الصلوات'),
            _soundChips(t, ['dhuhr', 'asr', 'maghrib', 'isha']),
            _label(t, 'الإقامة'),
            ToggleRow(label: 'الإقامة بعد الأذان (رسالة وعدّاد)', value: st.iqamaOn, t: t,
                onChange: (v) => _commit((s) => s.iqamaOn = v)),
            if (st.iqamaOn) ...[
              ToggleRow(label: 'صوت الإقامة', value: st.iqamaSound, t: t,
                  onChange: (v) => _commit((s) => s.iqamaSound = v)),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Audio.playIqama();
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon('volume', size: 15, color: t.text),
                      const SizedBox(width: 6),
                      Text('تجربة الصوت', style: TextStyle(color: t.text, fontSize: 12.5)),
                    ],
                  ),
                ),
              ),
              for (final k in fardKeys)
                AppStepper(
                  label: 'إقامة ${prayerNames[k]} بعد الأذان (دقيقة)',
                  value: st.iqamaMins[k] ?? 15,
                  min: 1,
                  max: 60,
                  step: 1,
                  t: t,
                  onChange: (v) => _commit((s) => s.iqamaMins = {...s.iqamaMins, k: v}),
                ),
            ],
          ],
        ),
      ),
      Section('تنبيه كل صلاة', icon: 'bell', t: t),
      Glass(
        t: t,
        child: Column(
          children: [
            for (final k in fardKeys)
              ToggleRow(
                label: prayerNames[k]!,
                value: st.alert[k] ?? true,
                t: t,
                onChange: (v) => _commit((s) => s.alert[k] = v),
              ),
            AppStepper(
              label: 'تذكير قبل الصلاة (دقيقة، 0 = إيقاف)',
              value: st.preMin,
              min: 0,
              max: 60,
              step: 5,
              t: t,
              onChange: (v) => _commit((s) => s.preMin = v),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _soundChips(AppTheme t, List<String> keys) {
    final st = SettingsStore.current;
    final cur = st.sound[keys.first] ?? 'adhan_9';
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      children: [
        for (final a in _adhans)
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                for (final k in keys) {
                  st.sound[k] = a.id;
                }
              });
              SettingsStore.save();
              if (a.id != 'none') Audio.playAdhan(a.id);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: cur == a.id ? t.primary.withValues(alpha: 0.22) : t.glass,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: cur == a.id ? t.primary : t.glassBorder),
              ),
              child: Text(a.label,
                  style: TextStyle(
                    color: cur == a.id ? t.primary : t.text,
                    fontSize: 12.5,
                    fontWeight: cur == a.id ? FontWeight.w700 : FontWeight.w400,
                  )),
            ),
          ),
      ],
    );
  }

  // ── المواقيت ──────────────────────────────────────────────────────────────
  List<Widget> _times(AppTheme t) {
    final st = SettingsStore.current;
    return [
      Section('حساب المواقيت', icon: 'clock', t: t),
      Glass(
        t: t,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _label(t, 'طريقة الحساب'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                for (final m in methods)
                  GestureDetector(
                    onTap: () => _commit((s) => s.method = m.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: st.method == m.key ? t.primary.withValues(alpha: 0.22) : t.glass,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: st.method == m.key ? t.primary : t.glassBorder),
                      ),
                      child: Text(m.value,
                          style: TextStyle(
                            color: st.method == m.key ? t.primary : t.text,
                            fontSize: 12.5,
                          )),
                    ),
                  ),
              ],
            ),
            _label(t, 'المذهب (للعصر)'),
            Segmented(
              items: const [
                (id: 'shafi', label: 'الجمهور', icon: null),
                (id: 'hanafi', label: 'حنفي', icon: null),
              ],
              value: st.madhab,
              t: t,
              onChange: (v) => _commit((s) => s.madhab = v),
            ),
            _label(t, 'ضبط الدقائق لكل صلاة'),
            for (final k in fardKeys)
              AppStepper(
                label: prayerNames[k]!,
                value: st.adjust[k] ?? 0,
                min: -30,
                max: 30,
                step: 1,
                t: t,
                fmt: (v) => v > 0 ? '+${ar('$v')} د' : '${ar('$v')} د',
                onChange: (v) => _commit((s) => s.adjust[k] = v),
              ),
          ],
        ),
      ),
    ];
  }

  // ── معلومات ───────────────────────────────────────────────────────────────
  List<Widget> _widget(AppTheme t) {
    Widget pill(String label, String provider) => Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 8),
          child: GestureDetector(
            onTap: () async {
              final ok = await pinWidget(provider);
              if (!mounted) return;
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
                content: Text(
                  ok
                      ? 'تمام، اتبع الخطوات اللي ظهرت على الشاشة'
                      : 'اللانشر ده مش بيضيف الويدجت لوحده. اضغط مطولًا على شاشة الموبايل واختار الويدجت من هناك.',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 13),
                ),
                behavior: SnackBarBehavior.floating,
              ));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: t.gold.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.gold.withValues(alpha: 0.4)),
              ),
              child: Text(label, style: TextStyle(color: t.text, fontSize: 14)),
            ),
          ),
        );

    return [
      Glass(
        t: t,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ويدجت على شاشة الموبايل', style: TextStyle(color: t.text, fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(
              'الويدجت بيوريك الصلاة القادمة والعدّاد، والمواقيت الخمسة وورد النهاردة. بيتحدّث لوحده كل ما تفتح التطبيق وتتحسب المواقيت.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.7),
            ),
            const SizedBox(height: 14),
            Wrap(
              children: [
                pill('ويدجت الصلاة', 'PrayerWidgetProvider'),
                pill('الويدجت الشاملة', 'AllWidgetProvider'),
                pill('ويدجت التلاوة', 'QuranWidgetProvider'),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'ويدجت التلاوة بيشغّل ويوقف ويغيّر السورة من على الشاشة نفسها.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Glass(
        t: t,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('شكل الكارت', style: TextStyle(color: t.text, fontSize: 16, fontWeight: FontWeight.w600)),
            _label(t, 'لون الكارت'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in const ['#0F1D3A', '#0C1216', '#101820', '#1E3A34', '#1B1206', '#000000'])
                  _swatch(t, c, SettingsStore.current.widget.bg == c, () {
                    SettingsStore.current.widget.bg = c;
                    _saveWidget();
                  }),
              ],
            ),
            _label(t, 'الشفافية'),
            Wrap(
              spacing: 8,
              children: [
                for (final o in const [('معتم', 235), ('وسط', 160), ('شفاف', 60)])
                  Chip2(o.$1, t: t, on: SettingsStore.current.widget.alpha == o.$2, onTap: () {
                    SettingsStore.current.widget.alpha = o.$2;
                    _saveWidget();
                  }),
              ],
            ),
            _label(t, 'لون الخط'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in const ['#FFFFFF', '#F4F2EA', '#E8E2D0', '#D9B36A'])
                  _swatch(t, c, SettingsStore.current.widget.text == c, () {
                    SettingsStore.current.widget.text = c;
                    _saveWidget();
                  }),
              ],
            ),
            _label(t, 'لون التمييز'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in const ['#D9B36A', '#3FA98C', '#FFFFFF', '#E2765E'])
                  _swatch(t, c, SettingsStore.current.widget.accent == c, () {
                    SettingsStore.current.widget.accent = c;
                    _saveWidget();
                  }),
              ],
            ),
            ToggleRow(
              label: 'التاريخ الهجري في الكارت',
              value: SettingsStore.current.widget.showHijri,
              onChange: (v) {
                SettingsStore.current.widget.showHijri = v;
                _saveWidget();
              },
              t: t,
            ),
            _label(t, 'صورة خلفية للويدجت'),
            Wrap(
              spacing: 8,
              children: [
                _pill(t, SettingsStore.current.widget.photo == null ? 'اختار صورة' : 'غيّر الصورة', () async {
                  final picked = await FilePicker.pickFiles(type: FileType.image);
                  if (picked.isEmpty) return;
                  final src = picked.first.path;
                  if (src == null) return;
                  try {
                    final dir = await getApplicationSupportDirectory();
                    final dest = File('${dir.path}/widget-bg.jpg');
                    await File(src).copy(dest.path);
                    SettingsStore.current.widget.photo = dest.path;
                    _saveWidget();
                  } catch (_) {
                    if (mounted) _say('مش عارف أحفظ الصورة، جرّب صورة تانية');
                  }
                }),
                if (SettingsStore.current.widget.photo != null)
                  _pill(t, 'شيل الصورة', () {
                    SettingsStore.current.widget.photo = null;
                    _saveWidget();
                  }),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'التعديل بيتحفظ ويظهر على الويدجت على طول.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    ];
  }

  void _saveWidget() {
    SettingsStore.save();
    pushWidgetStyle();
    if (mounted) setState(() {});
  }

  Widget _swatch(AppTheme t, String hex, bool on, VoidCallback onTap) {
    final c = Color(int.parse('FF${hex.substring(1)}', radix: 16));
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: c,
          shape: BoxShape.circle,
          border: Border.all(color: on ? t.gold : t.glassBorder, width: on ? 2.5 : 1),
        ),
        child: on ? Center(child: AppIcon('check', size: 15, color: c.computeLuminance() > 0.6 ? Colors.black : Colors.white)) : null,
      ),
    );
  }

  List<Widget> _more(AppTheme t) {
    return [
      Section('معلومات', icon: 'info', t: t),
      Glass(
        t: t,
        child: Column(
          children: [
            Text('الإصدار $_appVersion (كود $_appBuild)',
                style: TextStyle(color: t.text, fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text('بصيرة — مواقيت وأذان وورد وأذكار، بتشتغل أوفلاين بالكامل.',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.7)),
          ],
        ),
      ),
      Section('التراخيص', icon: 'book', t: t),
      Glass(
        t: t,
        child: Text(
          'نص القرآن: Tanzil.net (رسم عثماني). خط المصحف: Amiri Quran (SIL OFL).\n\n'
          'الأذان ١ و٢: CC0 (Aishatu98, Adam-synagda). الأذان ٣ و٤: CC BY-SA 4.0 (Andrewler, Aaqib Azeez/Atcovi) عبر Wikimedia Commons.\n\n'
          'أصوات الأذكار: CC0 (ibrahim_baig, Freesound).\n\n'
          'تلاوات القرآن: islamic.network و mp3quran.net.\n\n'
          'بيانات الطقس: Open-Meteo.com (CC BY 4.0).',
          textAlign: TextAlign.right,
          style: TextStyle(color: t.muted, fontSize: 12, height: 1.9),
        ),
      ),
      Section('النسخة الاحتياطية', icon: 'download', t: t),
      Glass(
        t: t,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'نسخة من إعداداتك ووردك ومفضلاتك في ملف واحد، تقدر تحفظه في درايف أو واتساب. الملف مش متشفّر، فحطه في مكان تثق فيه.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.7),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _pill(t, 'صدّر نسخة', () async {
                  final ok = await exportBackup();
                  if (!mounted) return;
                  _say(ok ? 'النسخة اتجهزت' : 'مش عارف أعمل النسخة، جرّب تاني');
                }),
                _pill(t, 'استرجع من ملف', () async {
                  final r = await importBackup();
                  if (!mounted) return;
                  if (r == true) {
                    await SettingsStore.load();
                    if (mounted) setState(() {});
                    _say('اترجعت. راجع إعداداتك، ولو كنت في مجموعة ادخل بكودها تاني.');
                  } else if (r == null) {
                    _say('مفيش ملف اتختار');
                  } else {
                    _say('الملف ده مش نسخة بصيرة صالحة');
                  }
                }),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'بعد الاسترجاع، عضوية المجموعة محتاجة لمسة واحدة: ادخل بكود المجموعة تاني.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _pill(AppTheme t, String label, void Function() onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: t.gold.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.gold.withValues(alpha: 0.4)),
          ),
          child: Text(label, style: TextStyle(color: t.text, fontSize: 14)),
        ),
      );

  void _say(String msg) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(msg, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13)),
        behavior: SnackBarBehavior.floating,
      ));

  Widget _label(AppTheme t, String text) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: Text(text, textAlign: TextAlign.right, style: TextStyle(color: t.muted, fontSize: 13.5)),
      );

  Widget _radioRow(AppTheme t, bool on, String name, String sub, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: on ? t.primary : t.glassBorder),
          color: on ? t.primary.withValues(alpha: 0.10) : Colors.transparent,
        ),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? t.primary : Colors.transparent,
                border: Border.all(color: on ? t.primary : t.glassBorder, width: 1.4),
              ),
              child: on
                  ? const Center(child: AppIcon('check', size: 11, color: Colors.white, stroke: 3))
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(name, style: TextStyle(color: t.text, fontSize: 14.5, fontWeight: FontWeight.w600)),
                  if (sub.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(sub,
                          textAlign: TextAlign.right,
                          style: TextStyle(color: t.muted, fontSize: 11.5)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
