import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';

import 'dart:io';

import 'package:flutter/services.dart';

import '../adhan_sound.dart';
import '../app_icon.dart';
import '../audio.dart';
import '../location.dart';
import '../markaz.dart';
import '../notifications.dart';
import '../power.dart';
import '../perm_sheet.dart';
import 'guide.dart';
import '../widget_ui.dart';
import '../icons.dart';
import '../island.dart';
import 'prayer.dart' show homeShapes;
import '../prayer.dart' hide fardKeys;
import '../settings.dart';
import '../theme.dart';
import '../widget_bridge.dart';
import '../backup.dart';
import '../rn_migrate.dart';
import '../remote.dart';
import '../util.dart';
import '../widgets.dart';
import 'alarm_doctor.dart';
import '../clock.dart';

const _tabs = <({String id, String label, String icon})>[
  (id: 'look', label: 'المظهر', icon: 'palette'),
  (id: 'widget', label: 'الويدجت', icon: 'grid'),
  (id: 'alerts', label: 'الأذان', icon: 'volume'),
  (id: 'times', label: 'المواقيت', icon: 'clock'),
  (id: 'adhkar', label: 'الأذكار', icon: 'sparkles'),
  (id: 'more', label: 'التشغيل', icon: 'lock'),
];

const _adhans = <({String id, String label})>[
  (id: 'adhan_9', label: 'أذان ١'),
  (id: 'adhan_8', label: 'أذان ٢'),
  (id: 'adhan_10', label: 'أذان ٣'),
  (id: 'none', label: 'بدون صوت'),
];

/// The version the about screen prints. `test/version_test.dart` keeps it equal to pubspec.
const String appVersion = '0.9.52';
const String appBuild = '324';

/// الإعدادات — المظهر، الأذان، حساب المواقيت، ومعلومات التطبيق.
class SettingsView extends StatefulWidget {
  final AppTheme t;
  const SettingsView({super.key, required this.t});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  String _tab = 'look';

  bool _canImportRn = false;

  bool? _powerOk;

  bool? _notifOk;
  bool? _exactOk;

  @override
  void initState() {
    super.initState();
    _loadWeather();
    _checkOldData();
    powerUnrestricted().then((v) {
      if (mounted) setState(() => _powerOk = v);
    });
    _loadPerms();
  }

  Future<void> _loadPerms() async {
    final n = await Notify.notificationsAllowed();
    final e = await Notify.exactAllowed();
    if (!mounted) return;
    setState(() {
      _notifOk = n;
      _exactOk = e;
    });
  }

  /// One permission, one line: what it is for in plain words, whether it is on, and a
  /// button that goes straight to the fix. Nothing here asks on its own.
  Widget _permRow(
    AppTheme t,
    String title,
    String sub,
    bool? ok,
    Future<void> Function() fix,
  ) {
    final good = ok == true;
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
              color: (good ? t.gold : t.muted).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: AppIcon(
              good ? 'check' : 'bell',
              size: 14,
              color: good ? t.gold : t.muted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sub,
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
                ),
              ],
            ),
          ),
          if (!good) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: () async {
                HapticFeedback.selectionClick();
                await fix();
                await _loadPerms();
                final p = await powerUnrestricted();
                if (mounted) setState(() => _powerOk = p);
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                backgroundColor: t.gold.withValues(alpha: 0.12),
              ),
              child: Text(
                'إصلاح',
                style: TextStyle(
                  color: t.gold,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _checkOldData() async {
    final can = await canOfferRnMigration();
    if (!mounted || !can) return;
    setState(() => _canImportRn = true);
  }

  void _commit(void Function(Settings s) f) {
    HapticFeedback.selectionClick();
    setState(() => f(SettingsStore.current));
    SettingsStore.save();
    Notify.replanSoon();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Stack(
      children: [
        SingleChildScrollView(
          primary: false,
          padding: EdgeInsets.fromLTRB(
            20,
            topPad(context) + ds.bar + 34,
            20,
            210,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'الإعدادات',
                    style: TextStyle(
                      color: t.text,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  AppIcon('settings', size: 22, color: t.gold),
                ],
              ),
              const SizedBox(height: 16),
              ...switch (_tab) {
                'alerts' => _alerts(t),
                'widget' => _widget(t),
                'times' => _times(t),
                'adhkar' => _adhkar(t),
                'more' => _more(t),
                _ => _look(t),
              },
            ],
          ),
        ),
        Sidebar(
          items: _tabs,
          value: _tab,
          onChange: (v) => setState(() => _tab = v),
          t: t,
        ),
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
            for (final th in [
              for (final x in themes) themedTheme(x.id, st.themeEdits),
            ])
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              th.name,
                              style: TextStyle(color: t.text, fontSize: 11.5),
                              maxLines: 1,
                              overflow: TextOverflow.visible,
                              softWrap: false,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => _editTheme(th, t),
                            child: Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: AppIcon('palette', size: 12, color: t.gold),
                            ),
                          ),
                        ],
                      ),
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
            for (final sh in homeShapes)
              _radioRow(
                t,
                st.homeShape == sh.id,
                sh.name,
                sh.sub,
                () => _commit((s) => s.homeShape = sh.id),
              ),
            Text(
              'الشكل بيتغيّر على طول، واللون اللي فوق بيفضل زي ما هو. الاختيار بيتحفظ مع باقي إعداداتك.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12, height: 1.7),
            ),
          ],
        ),
      ),
      Section('أيقونة التطبيق', icon: 'sparkles', t: t),
      Glass(
        t: t,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'الأيقونة بتتغير لوحدها مع المناسبات حسب التقويم الهجري: رمضان، عيد الفطر، عيد الأضحى. '
              'أو اختار واحدة تفضل زي ما هي.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.7),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                // «تلقائي» shows the icon the calendar is asking for today, not a generic mark.
                _iconChip(
                  t,
                  st,
                  'auto',
                  'تلقائي',
                  'assets/icons/icon_${autoIconId(clockNow())}.png',
                ),
                for (final v in appIconVariants)
                  _iconChip(
                    t,
                    st,
                    v.id,
                    v.label,
                    'assets/icons/icon_${v.id}.png',
                  ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  // ── الأذان ────────────────────────────────────────────────────────────────
  bool _msgBusy = false;

  /// رسايل المستخدمين: الترحيب والإعلانات، بتيجي من ملف الإعدادات المنشور.
  List<Widget> _messages(AppTheme t) {
    final w = Remote.welcome();
    final notes = Remote.notes();
    return [
      Section('رسايل المستخدمين', icon: 'bell', t: t),
      Glass(
        t: t,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'رسالة الترحيب — بتظهر مرة واحدة لكل واحد أول ما يفتح التطبيق',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: t.text,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (w == null)
              Text(
                'مفيش رسالة ترحيب متحمّلة. دوس تحديث.',
                textAlign: TextAlign.right,
                style: TextStyle(color: t.muted, fontSize: 12),
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.glass,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: t.glassBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      w.title,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: t.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (w.body.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        w.body,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: t.muted,
                          fontSize: 12,
                          height: 1.7,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Text(
              notes.isEmpty
                  ? 'مفيش إعلانات منشورة دلوقتي.'
                  : 'إعلانات منشورة (${ar('${notes.length}')}):',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            for (final n in notes)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  n.title.isEmpty ? n.body : '${n.title} — ${n.body}',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.text, fontSize: 12.5, height: 1.6),
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip2(
                  _msgBusy ? 'بيحدّث...' : 'تحديث من السيرفر',
                  t: t,
                  on: _msgBusy,
                  onTap: _msgBusy
                      ? null
                      : () async {
                          setState(() => _msgBusy = true);
                          await Remote.refresh(force: true);
                          if (!mounted) return;
                          setState(() => _msgBusy = false);
                          _say(
                            Remote.cfg == null
                                ? 'مش قادر أوصل للسيرفر، جرّب تاني'
                                : 'الرسايل اتحدّثت',
                          );
                        },
                ),
                Chip2(
                  'اعرض البوب أب',
                  t: t,
                  onTap: () => Remote.maybeShowWelcome(context, t),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              Remote.cfg == null
                  ? 'بتشوف دلوقتي النسخة الافتراضية اللي جوه التطبيق (لسه ما اتوصلش بالسيرفر).'
                  : 'بتشوف آخر نسخة محفوظة من السيرفر — شغالة أوف لاين برضه.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.gold, fontSize: 11.5),
            ),
            const SizedBox(height: 8),
            Text(
              'الرسايل بتتكتب وتتنشر من لوحة التحكم على الويب، والتطبيق بيقراها أول ما يفتح مع النت ويحفظها — فبتوصل لكل الناس من غير تحديث للتطبيق. الإرسال من الموبايل نفسه محتاج سيرفر صغير (Worker) ومفتاح، وده لسه مش متفعّل.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11, height: 1.7),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _alerts(AppTheme t) {
    final st = SettingsStore.current;
    return [
      ..._messages(t),
      Section('التنبيهات والأذان', icon: 'volume', t: t),
      Glass(
        t: t,
        child: Column(
          children: [
            ToggleRow(
              label: 'تنبيهات الأذان',
              value: st.alertsOn,
              t: t,
              onChange: (v) => _commit((s) => s.alertsOn = v),
            ),
            ToggleRow(
              label: 'نغمة قصيرة لما تعلّم صلاة',
              value: st.doneSound,
              t: t,
              onChange: (v) => _commit((s) => s.doneSound = v),
            ),
            ToggleRow(
              label: 'عدّاد الصلاة القادمة في الإشعارات',
              value: st.statusNotif,
              t: t,
              onChange: (v) => _commit((s) => s.statusNotif = v),
            ),
            ToggleRow(
              // الكود بيذكّر كل ١٥ دقيقة (قرار ٦ ديسمبر)، والنص كان لسه بيقول ٥.
              label: 'تذكير كل ١٥ دقيقة لحد ما تسجّل الصلاة',
              value: st.nudge,
              t: t,
              onChange: (v) => _commit((s) => s.nudge = v),
            ),
            ToggleRow(
              label: 'الأذان يعدّي وضع عدم الإزعاج',
              value: st.dndBypass,
              t: t,
              onChange: (v) => _commit((s) => s.dndBypass = v),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'ده بيسمح لإشعار الأذان بس إنه يعدّي. التطبيق مش بيغيّر وضع عدم الإزعاج ولا صوت الموبايل.',
                textAlign: TextAlign.right,
                style: TextStyle(color: t.muted, fontSize: 11, height: 1.6),
              ),
            ),
            ToggleRow(
              label: 'قفل الشاشة عند دخول الوقت',
              value: st.lock,
              t: t,
              onChange: (v) => _commit((s) => s.lock = v),
            ),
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
            _label(t, 'مستوى صوت الأذان داخل التطبيق: ${ar(st.adhanVol)}٪'),
            AppSlider(
              t: t,
              value: st.adhanVol / 100,
              onChanged: (v) {
                final pct = (v * 100).round();
                setState(() => st.adhanVol = pct);
                // He hears the change on the sound already playing, not after saving.
                AdhanSound.volume(pct);
                SettingsStore.save();
              },
            ),
            ToggleRow(
              label: 'يبدأ هادي ويرتفع في أول ثانيتين',
              value: st.adhanFade,
              t: t,
              onChange: (v) => _commit((s) => s.adhanFade = v),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                Chip2(
                  'جرّب الصوت',
                  t: t,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    final id = st.sound['fajr'] ?? 'adhan_9';
                    if (id != 'none') AdhanSound.preview(id);
                  },
                ),
                Chip2(
                  'إيقاف',
                  t: t,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    AdhanSound.stop();
                  },
                ),
              ],
            ),
            _label(t, 'أذان الفجر'),
            _soundChips(t, ['fajr']),
            _label(t, 'أذان باقي الصلوات'),
            _soundChips(t, ['dhuhr', 'asr', 'maghrib', 'isha']),
            _label(t, 'الإقامة'),
            ToggleRow(
              label: 'الإقامة بعد الأذان (رسالة وعدّاد)',
              value: st.iqamaOn,
              t: t,
              onChange: (v) => _commit((s) => s.iqamaOn = v),
            ),
            if (st.iqamaOn) ...[
              ToggleRow(
                label: 'صوت الإقامة',
                value: st.iqamaSound,
                t: t,
                onChange: (v) => _commit((s) => s.iqamaSound = v),
              ),
              if (st.iqamaSound)
                ToggleRow(
                  label: 'نغمة الإقامة الجديدة (تسجيلك)',
                  value: st.iqamaTone,
                  t: t,
                  onChange: (v) => _commit((s) => s.iqamaTone = v),
                ),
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
                      Text(
                        'تجربة الصوت',
                        style: TextStyle(color: t.text, fontSize: 12.5),
                      ),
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
                  onChange: (v) =>
                      _commit((s) => s.iqamaMins = {...s.iqamaMins, k: v}),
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
              label: 'تنبيه قبل الأذان بـ(دقيقة، 0 = إيقاف)',
              value: st.preMin,
              min: 0,
              max: 60,
              step: 5,
              t: t,
              onChange: (v) => _commit((s) => s.preMin = v),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'ده تنبيه قبل الأذان. أما لو الأذان جاء وما علّمتش الصلاة، التطبيق يذكّرك كل '
                '١٥ دقيقة لمدة ساعتين، وبيقف أول ما تعلّم عليها.',
                textAlign: TextAlign.right,
                style: TextStyle(color: t.muted, fontSize: 11, height: 1.6),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _adhkar(AppTheme t) {
    final st = SettingsStore.current;
    return [
      Section('شريط الأذكار', icon: 'sparkles', t: t),
      Glass(
        t: t,
        child: Column(
          children: [
            ToggleRow(
              label: 'شريط الأذكار: ذكر فوق أي تطبيق',
              value: st.islandOn,
              t: t,
              onChange: (v) async {
                _commit((s) => s.islandOn = v);
                if (v) {
                  await Island.schedule(SettingsStore.current.islandMin);
                  await Island.showNow();
                } else {
                  await Island.stop();
                }
              },
            ),
            if (st.islandOn)
              AppStepper(
                label: 'كل كام دقيقة',
                value: st.islandMin,
                min: 10,
                max: 120,
                step: 10,
                t: t,
                onChange: (v) async {
                  _commit((s) => s.islandMin = v);
                  await Island.schedule(v);
                },
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'شريط صغير بيطلع فوق أي تطبيق و بينبّهك بذكر، بيتبدّل بين «صلي على محمد» و «استغفر الله». '
                'بيشتغل و التطبيق مقفول. عشان يطلع فوق التطبيقات محتاج إذن «الظهور فوق التطبيقات»؛ '
                'ولو الإذن مش مفتوح بيطلع كإشعار عادي بدل الشريط.',
                textAlign: TextAlign.right,
                style: TextStyle(color: t.muted, fontSize: 11, height: 1.6),
              ),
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
                color: cur == a.id
                    ? t.primary.withValues(alpha: 0.22)
                    : t.glass,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: cur == a.id ? t.primary : t.glassBorder,
                ),
              ),
              child: Text(
                a.label,
                style: TextStyle(
                  color: cur == a.id ? t.primary : t.text,
                  fontSize: 12.5,
                  fontWeight: cur == a.id ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _pickMarkaz() async {
    final t = widget.t;
    final picked = await showModalBottomSheet<Markaz>(
      context: context,
      backgroundColor: t.bgMid,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          height: MediaQuery.of(c).size.height * 0.8,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'اختار المركز',
                  style: TextStyle(
                    color: t.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    for (final g in markazByGov) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 4),
                        child: Text(
                          g.gov,
                          style: TextStyle(
                            color: t.gold,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      for (final m in g.items)
                        InkWell(
                          onTap: () => Navigator.pop(c, m),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Row(
                              children: [
                                Text(
                                  m.name,
                                  style: TextStyle(color: t.text, fontSize: 16),
                                ),
                                const Spacer(),
                                if (Loc.city == m.name)
                                  AppIcon('check', size: 16, color: t.gold),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    await Loc.setMarkaz(picked.name, picked.lat, picked.lon);
    if (mounted) setState(() {});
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
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'اسم المدينة',
                        style: TextStyle(color: t.text, fontSize: 13.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        Loc.label,
                        style: TextStyle(color: t.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _pill(t, 'تغيير', () async {
                  final name = await showDialog<String>(
                    context: context,
                    builder: (_) =>
                        _CityDialog(t: t, initial: Loc.named ? Loc.city : ''),
                  );
                  if (name == null) return;
                  await Loc.setName(name);
                  if (mounted) setState(() {});
                }),
              ],
            ),
            const SizedBox(height: 12),
            // A town from the built-in list: its own coordinates, so the times do not come from
            // the governorate capital when the GPS is off.
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'المركز',
                        style: TextStyle(color: t.text, fontSize: 13.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'اختار مدينتك من القايمة لو الموقع مقفول',
                        style: TextStyle(color: t.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                _pill(t, 'القايمة', _pickMarkaz),
              ],
            ),
            const SizedBox(height: 14),
            _label(t, 'تعديل التاريخ الهجري'),
            Wrap(
              spacing: 8,
              children: [
                for (final v in const [-2, -1, 0, 1, 2])
                  Chip2(
                    v == 0
                        ? 'زي ما هو'
                        : (v > 0 ? '+${ar('$v')} يوم' : '${ar('$v')} يوم'),
                    t: t,
                    on: st.hijriShift == v,
                    onTap: () => _commit((s) => s.hijriShift = v),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'لو الهجري عندك فرق يوم عن المسجد أو التقويم الرسمي، عدّله من هنا. التعديل بيمشي على الكارت والأيقونة والويدجت.',
                textAlign: TextAlign.right,
                style: TextStyle(color: t.muted, fontSize: 11, height: 1.6),
              ),
            ),
            const SizedBox(height: 14),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: st.method == m.key
                            ? t.primary.withValues(alpha: 0.22)
                            : t.glass,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: st.method == m.key ? t.primary : t.glassBorder,
                        ),
                      ),
                      child: Text(
                        m.value,
                        style: TextStyle(
                          color: st.method == m.key ? t.primary : t.text,
                          fontSize: 12.5,
                        ),
                      ),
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

  // ── الويدجت ───────────────────────────────────────────────────────────────
  WidgetCfg? _wd;
  /// الويدجت اللي بنعدّل ستايله دلوقتي: all | now | roofa | ayah
  String _wSel = 'all';
  bool _wdDirty = false;
  bool _wMore = false;
  bool _photoBusy = false;
  int? _wTemp;
  int _wCode = 0;

  WidgetCfg get _w => _wd ??= WidgetCfg.fromJson(
    SettingsStore.current.widgetStyleFor(_wSel).toJson(),
  );

  static const _wNames = {
    'all': 'الشاملة',
    'now': 'المشغّل',
    'roofa': 'البطاقة',
    'ayah': 'آية اليوم',
    'glass': 'الزجاجية',
  };

  void _editW(void Function(WidgetCfg c) f) {
    HapticFeedback.selectionClick();
    setState(() {
      _wdDirty = true;
      f(_w);
    });
  }

  void _saveW() {
    SettingsStore.current.setWidgetStyle(_wSel, _w);
    SettingsStore.save();
    pushWidgetStyle();
    setState(() => _wdDirty = false);
    _say('ويدجت ${_wNames[_wSel]} اتحدّث على الشاشة الرئيسية');
  }

  Future<void> _loadWeather() async {
    await refreshWidgetWeather();
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString('widget-weather');
      if (raw == null) return;
      final j = jsonDecode(raw);
      if (j is! Map) return;
      if (!mounted) return;
      setState(() {
        _wTemp = j['t'] is num ? (j['t'] as num).toInt() : null;
        _wCode = j['c'] is num ? (j['c'] as num).toInt() : 0;
      });
    } catch (_) {}
  }

  String _wIcon(int code) {
    final h = clockNow().hour;
    final night = h < 6 || h >= 18;
    if (code <= 1) return night ? 'moon' : 'sun';
    if (code == 2) return night ? 'moon' : 'cloudSun';
    return 'cloud';
  }

  Future<void> _pickWidgetPhoto() async {
    if (_photoBusy) return;
    setState(() => _photoBusy = true);
    try {
      final picked = await FilePicker.pickFiles(type: FileType.image);
      if (picked.isEmpty) return;
      final src = picked.first.path;
      if (src == null) return;
      final dir = await getApplicationSupportDirectory();
      // a new file name every time: a reused name can show the old picture from the cache
      final dest = File(
        '${dir.path}/widget-bg-${clockNow().millisecondsSinceEpoch}.jpg',
      );
      await File(src).copy(dest.path);
      final old = _w.photo;
      _editW((c) {
        c.photo = dest.path;
        c.photoZoom = 1;
        c.photoX = 0.5;
        c.photoY = 0.5;
      });
      if (old != null && old != dest.path) {
        try {
          await File(old).delete();
        } catch (_) {}
      }
    } catch (_) {
      if (mounted) _say('مش عارف أحفظ الصورة، جرّب صورة تانية');
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  ({String greg, String hijri, String name, String countdown}) _previewText() {
    var greg = '';
    var hijri = '';
    var name = '';
    var cd = '';
    try {
      final now = clockNow();
      final st = SettingsStore.current;
      final y = computeDay(
        Loc.lat,
        Loc.lon,
        now.subtract(const Duration(days: 1)),
        st,
      );
      final t0 = computeDay(Loc.lat, Loc.lon, now, st);
      final tm = computeDay(
        Loc.lat,
        Loc.lon,
        now.add(const Duration(days: 1)),
        st,
      );
      final np = nextPrayer(t0, now, y, tm);
      name = prayerNames[np.key] ?? '';
      final d = np.time.difference(now);
      final hh = d.inHours;
      final mm = d.inMinutes % 60;
      String hour(int n) => n == 1
          ? 'ساعة'
          : n == 2
          ? 'ساعتين'
          : '${ar('$n')} ساعات';
      String min(int n) => n == 1
          ? 'دقيقة'
          : n == 2
          ? 'دقيقتين'
          : '${ar('$n')} دقايق';
      final left = hh <= 0
          ? min(mm)
          : mm == 0
          ? hour(hh)
          : '${hour(hh)} و${min(mm)}';
      cd = '$name خلال $left';
      hijri = hijriText(now, maghrib: t0.maghrib);
      greg = gregDay(now);
    } catch (_) {}
    return (greg: greg, hijri: hijri, name: name, countdown: cd);
  }

  List<Widget> _widget(AppTheme t) {
    final w = _w;
    final pv = _previewText();
    final hasPhoto = w.photo != null && File(w.photo!).existsSync();

    Widget pill(String label, String provider) => Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 8),
      child: GestureDetector(
        onTap: () async {
          final ok = await pinWidget(provider);
          if (!mounted) return;
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                ok ? 'تمام، اتبع الخطوات اللي ظهرت على الشاشة' : 'اللانشر ده مش بيضيف الويدجت لوحده. اضغط مطولًا على شاشة الموبايل واختار الويدجت من هناك.',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 13),
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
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

    Widget swatches(
      List<String> list,
      String current,
      void Function(String) pick,
    ) {
      final all = list.any((c) => c.toLowerCase() == current.toLowerCase())
          ? list
          : [current, ...list];
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final c in all)
            _swatch(
              t,
              c,
              current.toLowerCase() == c.toLowerCase(),
              () => pick(c),
            ),
        ],
      );
    }

    Widget seg(List<String> labels, int idx, void Function(int) pick) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < labels.length; i++)
          GestureDetector(
            onTap: () => pick(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: i == idx ? t.gold.withValues(alpha: 0.20) : t.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: i == idx ? t.gold : t.muted.withValues(alpha: 0.22),
                ),
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  color: i == idx ? t.text : t.muted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          ),
      ],
    );

    return [
      Glass(
        t: t,
        padding: const EdgeInsets.all(14),
        child: WidgetCardPreview(
          w: w,
          t: t,
          greg: pv.greg,
          hijri: pv.hijri,
          nextName: pv.name,
          countdown: pv.countdown,
          city: cityLabel(),
          temp: _wTemp,
          weatherIcon: _wIcon(_wCode),
        ),
      ),
      const SizedBox(height: 12),
      Glass(
        t: t,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'بتظبّط أنهي ويدجت؟',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: t.text,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'كل ويدجت بقى ليه ألوانه وزواياه وخطه لوحده. اللي تختاره هنا هو اللي بيتغيّر في الإعدادات اللي تحته، ومش بيأثر على التلاتة التانيين.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in const ['all', 'now', 'roofa', 'ayah', 'glass'])
                  GestureDetector(
                    onTap: () {
                      if (id == _wSel) return;
                      HapticFeedback.selectionClick();
                      if (_wdDirty) _saveW();
                      setState(() {
                        _wSel = id;
                        _wd = null;
                        _wdDirty = false;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: id == _wSel
                            ? t.gold.withValues(alpha: 0.20)
                            : t.card,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: id == _wSel
                              ? t.gold
                              : t.muted.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (id == _wSel) ...[
                            AppIcon('check', size: 13, color: t.gold),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            _wNames[id] ?? id,
                            style: TextStyle(
                              color: id == _wSel ? t.text : t.muted,
                              fontSize: 13,
                              fontWeight: id == _wSel
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (_wdDirty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'فيه تعديلات لسه متحفظتش على ويدجت ${_wNames[_wSel]}.',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.muted, fontSize: 11.5),
                ),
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
            Text(
              'الويدجتات — شوف شكلها الأول وبعدين ضيفها للشاشة',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            for (final wg in const [
              (name: 'البطاقة', desc: 'ساعة كبيرة، اسم اليوم بخط الرقعة، والمواقيت الستة', provider: 'RoofaWidgetProvider', img: 'assets/widget_previews/roofa.png'),
              (name: 'الشاملة', desc: 'الوقت الفاضل على الصلاة الجاية، المدينة، والمواقيت', provider: 'AllWidgetProvider', img: 'assets/widget_previews/all.png'),
              (name: 'المشغّل', desc: 'العدّاد مع أزرار التلاوة والسورة اللي بتتقرا', provider: 'NowTilesWidgetProvider', img: 'assets/widget_previews/now.png'),
              (name: 'آية اليوم', desc: 'آية قصيرة بتتغيّر كل يوم', provider: 'AyahWidgetProvider', img: 'assets/widget_previews/ayah.png'),
              (name: 'الزجاجية', desc: 'اليوم والعدّاد والتاريخين الهجري والميلادي وباقي رمضان في كارت زجاجي', provider: 'GlassWidgetProvider', img: 'assets/widget_previews/glass.png'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Glass(
                  t: t,
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(wg.img, fit: BoxFit.cover, height: 130, width: double.infinity),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(wg.name,
                                    textAlign: TextAlign.right,
                                    style: TextStyle(color: t.text, fontSize: 14, fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text(wg.desc,
                                    textAlign: TextAlign.right,
                                    style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.5)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () async {
                              final ok = await pinWidget(wg.provider);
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
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                color: t.gold,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Text('إضافة للشاشة',
                                  style: TextStyle(color: Color(0xFF0A0D11), fontSize: 12.5, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            Text(
              'لو الجهاز مش بيدعم الإضافة من جوه التطبيق، ضيفه من قائمة الويدجت في الشاشة الرئيسية.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11),
            ),
            _label(t, 'لون الكارت'),
            swatches(widgetBgColors, w.bg, (c) => _editW((x) => x.bg = c)),
            _label(t, 'الشفافية: ${((w.alpha / 255) * 100).round()}%'),
            AppSlider(
              t: t,
              value: w.alpha / 255,
              onChanged: (v) => _editW((x) => x.alpha = (v * 255).round()),
            ),
            Wrap(
              spacing: 8,
              children: [
                Chip2(
                  'شفاف تمامًا',
                  t: t,
                  on: w.alpha < 12,
                  onTap: () => _editW((x) => x.alpha = 0),
                ),
                Chip2(
                  'معتم',
                  t: t,
                  on: w.alpha >= 12,
                  onTap: () => _editW((x) => x.alpha = 235),
                ),
              ],
            ),
            if (_wSel == 'all') ...[
            _label(t, 'اللي يظهر في السطر'),
            ToggleRow(
              label: 'المدينة',
              value: w.showCity,
              onChange: (v) => _editW((x) => x.showCity = v),
              t: t,
            ),
            ToggleRow(
              label: 'التاريخ الهجري',
              value: w.showHijri,
              onChange: (v) => _editW((x) => x.showHijri = v),
              t: t,
            ),
            ToggleRow(
              label: 'التاريخ الميلادي',
              value: w.showGreg,
              onChange: (v) => _editW((x) => x.showGreg = v),
              t: t,
            ),
            ToggleRow(
              label: 'درجة الحرارة والأيقونة',
              value: w.showWeather,
              onChange: (v) => _editW((x) => x.showWeather = v),
              t: t,
            ),
            ],
            if (_wSel == 'all' || _wSel == 'roofa') ...[
            const SizedBox(height: 18),
            _label(t, 'بطاقة بصيرة — معاينة حيّة'),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: RoofaCardPreview(w: w, t: t, greg: pv.greg, hijri: pv.hijri),
            ),
            Text(
              'دي معاينة بترسم نفس منطق الويدجت: مفيش إطار، والحبر بيتكيّف مع ورق الحائط.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11.5),
            ),
            _label(t, 'بطاقة بصيرة — اسم اليوم'),
            seg(
              ['الأربعـــعاء', 'الأربعاء'],
              w.roofaDay == 'plain' ? 1 : 0,
              (i) => _editW((x) => x.roofaDay = i == 0 ? 'kashida' : 'plain'),
            ),
            Text(
              'الشمال: كشيدة بتطوّل الحروف. اليمين: من غير تطويل.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11.5),
            ),
            _label(t, 'الوقت الجاي'),
            seg(
              ['كبسولة', 'بلون الأكسنت', 'بدون'],
              w.roofaPrayer == 'accent' ? 1 : (w.roofaPrayer == 'none' ? 2 : 0),
              (i) => _editW((x) => x.roofaPrayer = i == 0 ? 'pill' : (i == 1 ? 'accent' : 'none')),
            ),
            _label(t, 'السطر العلوي'),
            seg(
              ['هجري + ميلادي', 'هجري', 'ميلادي', 'بدون'],
              w.roofaTop == 'greg' ? 2 : (w.roofaTop == 'hijri' ? 1 : (w.roofaTop == 'none' ? 3 : 0)),
              (i) => _editW((x) => x.roofaTop = i == 0 ? 'both' : (i == 1 ? 'hijri' : (i == 2 ? 'greg' : 'none'))),
            ),
            _label(t, 'لون الأكسنت'),
            swatches(widgetAccentColors, w.roofaAccent, (c) => _editW((x) => x.roofaAccent = c)),
            _label(t, 'لون الحبر'),
            seg(
              ['تلقائي', 'أبيض', 'غامق'],
              w.roofaInk == 'white' ? 1 : (w.roofaInk == 'dark' ? 2 : 0),
              (i) => _editW((x) => x.roofaInk = i == 0 ? 'auto' : (i == 1 ? 'white' : 'dark')),
            ),
            Text(
              'تلقائي = حسب لون ورق الحائط. لو الشكل مش عاجبك اختار اللون بنفسك.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11.5),
            ),
            ToggleRow(
              label: 'كارت خلف الكلام',
              value: w.roofaCard,
              onChange: (v) => _editW((x) => x.roofaCard = v),
              t: t,
            ),
            if (w.roofaCard) ...[
              _label(t, 'نصف قطر الكارت: ${w.roofaRadius}'),
              AppSlider(
                t: t,
                value: w.roofaRadius / 100,
                onChanged: (v) => _editW((x) => x.roofaRadius = (v * 100).round()),
              ),
            ],
            ],
            const SizedBox(height: 6),
            Text(
              'طريقة الحساب (${SettingsStore.current.method}) والمذهب (${SettingsStore.current.madhab}) وتعديل الهجري بتتظبط من إعدادات الصلاة، والبطاقة بتقرأ نفس القيم — فمستحيل يختلفوا.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Chip2(
                'إعدادات الحساب',
                t: t,
                on: true,
                onTap: () => setState(() => _tab = 'prayer'),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Chip2(
                _wdDirty ? 'حفظ التعديلات' : 'محفوظ',
                t: t,
                on: _wdDirty,
                onTap: _wdDirty ? _saveW : null,
              ),
            ),
            if (_wdDirty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'التعديلات مش هتظهر على الويدجت غير بعد ما تدوس حفظ.',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.muted, fontSize: 11.5),
                ),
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
            GestureDetector(
              onTap: () => setState(() => _wMore = !_wMore),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _wMore
                          ? 'إخفاء'
                          : 'لون الخط، الصورة، الزوايا، الأيقونات، الخط',
                      textAlign: TextAlign.left,
                      style: TextStyle(color: t.muted, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'المزيد',
                    style: TextStyle(
                      color: t.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (_wMore) ...[
              _label(t, 'صورة خلفية للويدجت'),
              Wrap(
                spacing: 8,
                children: [
                  Chip2(
                    _photoBusy
                        ? 'جاري التجهيز...'
                        : (hasPhoto ? 'تغيير الصورة' : 'اختيار صورة من الجوال'),
                    t: t,
                    on: hasPhoto,
                    onTap: _pickWidgetPhoto,
                  ),
                  if (hasPhoto)
                    Chip2(
                      'إزالة الصورة',
                      t: t,
                      onTap: () => _editW((x) => x.photo = null),
                    ),
                ],
              ),
              if (hasPhoto) ...[
                _label(t, 'قصّ الصورة'),
                SizedBox(
                  height: 150,
                  child: PhotoBox(
                    path: w.photo!,
                    zoom: w.photoZoom,
                    cx: w.photoX,
                    cy: w.photoY,
                    radius: w.radius.toDouble(),
                    dim: 0.25,
                    hint: true,
                    t: t,
                    onMove: (cx, cy) => _editW((x) {
                      x.photoX = cx;
                      x.photoY = cy;
                    }),
                  ),
                ),
                _label(t, 'التكبير'),
                AppSlider(
                  t: t,
                  value: ((w.photoZoom - 1) / 3).clamp(0.0, 1.0),
                  onChanged: (v) => _editW((x) => x.photoZoom = 1 + v * 3),
                ),
              ],
              _label(t, 'لون الخط'),
              swatches(
                widgetTextColors,
                w.text,
                (c) => _editW((x) => x.text = c),
              ),
              ToggleRow(
                label: 'ألوان تتأقلم مع الخلفية (أسود أو أبيض حسب الصورة)',
                value: w.auto,
                onChange: (v) => _editW((x) => x.auto = v),
                t: t,
              ),
              _label(t, 'لون التمييز (الصلاة القادمة)'),
              swatches(
                widgetAccentColors,
                w.accent,
                (c) => _editW((x) => x.accent = c),
              ),
              _label(t, 'استدارة الزوايا: ${w.radius}'),
              AppSlider(
                t: t,
                value: (w.radius / 48).clamp(0.0, 1.0),
                onChanged: (v) => _editW((x) => x.radius = (v * 48).round()),
              ),
              if (_wSel != 'ayah') ...[
              _label(t, 'شكل الأيقونات'),
              Wrap(
                spacing: 8,
                children: [
                  Chip2(
                    'بلون التمييز',
                    t: t,
                    on: w.iconStyle == 'accent',
                    onTap: () => _editW((x) => x.iconStyle = 'accent'),
                  ),
                  Chip2(
                    'بلون النص',
                    t: t,
                    on: w.iconStyle == 'text',
                    onTap: () => _editW((x) => x.iconStyle = 'text'),
                  ),
                  Chip2(
                    'بدون أيقونات',
                    t: t,
                    on: w.iconStyle == 'none',
                    onTap: () => _editW((x) => x.iconStyle = 'none'),
                  ),
                ],
              ),
              _label(t, 'خط اسم الصلاة'),
              Wrap(
                spacing: 8,
                children: [
                  Chip2(
                    'المرعي',
                    t: t,
                    on: w.font == 'almarai',
                    onTap: () => _editW((x) => x.font = 'almarai'),
                  ),
                  Chip2(
                    'رقعة',
                    t: t,
                    on: w.font == 'ruqaa',
                    onTap: () => _editW((x) => x.font = 'ruqaa'),
                  ),
                  Chip2(
                    'أميري',
                    t: t,
                    on: w.font == 'amiri',
                    onTap: () => _editW((x) => x.font = 'amiri'),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'التلات خطوط مجانية برخصة OFL ومرفقة مع التطبيق.',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.muted, fontSize: 11),
                ),
              ),
              ],
              _label(t, 'لغة اسم المدينة'),
              Wrap(
                spacing: 8,
                children: [
                  Chip2(
                    'عربي',
                    t: t,
                    on: SettingsStore.current.cityLang == 'ar',
                    onTap: () {
                      setState(() {
                        SettingsStore.current.cityLang = 'ar';
                        _wdDirty = true;
                      });
                    },
                  ),
                  Chip2(
                    'English',
                    t: t,
                    on: SettingsStore.current.cityLang == 'en',
                    onTap: () {
                      setState(() {
                        SettingsStore.current.cityLang = 'en';
                        _wdDirty = true;
                      });
                    },
                  ),
                ],
              ),
              if (_wSel == 'all') ...[
              _label(t, 'بطاقة المواقيت'),
              ToggleRow(
                label: 'الأيقونات',
                value: w.showIcons,
                onChange: (v) => _editW((x) => x.showIcons = v),
                t: t,
              ),
              ToggleRow(
                label: 'عدّاد تنازلي بدل الساعة',
                value: w.countdown,
                onChange: (v) => _editW((x) => x.countdown = v),
                t: t,
              ),
              ToggleRow(
                label: 'تمييز الصلاة القادمة باللون',
                value: w.highlight,
                onChange: (v) => _editW((x) => x.highlight = v),
                t: t,
              ),
              _label(t, 'الصلوات اللي تظهر في الشريط السفلي'),
              Wrap(
                spacing: 8,
                children: [
                  for (final p in const [
                    ('fajr', 'الفجر'),
                    ('dhuhr', 'الظهر'),
                    ('asr', 'العصر'),
                    ('maghrib', 'المغرب'),
                    ('isha', 'العشاء'),
                  ])
                    Chip2(
                      p.$2,
                      t: t,
                      on: w.rowOn[p.$1] != false,
                      onTap: () {
                        _editW((x) => x.rowOn[p.$1] = x.rowOn[p.$1] == false);
                      },
                    ),
                ],
              ),
              _label(t, 'لون أيقونات بطاقة المواقيت'),
              swatches(
                widgetAccentColors,
                w.iconTint.isEmpty ? w.accent : w.iconTint,
                (c) => _editW((x) => x.iconTint = c),
              ),
              _label(t, 'لون خلفية بطاقة المواقيت'),
              swatches(
                widgetBgColors,
                w.prayBg,
                (c) => _editW((x) => x.prayBg = c),
              ),
              _label(t, 'استدارة بطاقة المواقيت: ${w.prayRadius}'),
              AppSlider(
                t: t,
                value: (w.prayRadius / 48).clamp(0.0, 1.0),
                onChanged: (v) =>
                    _editW((x) => x.prayRadius = (v * 48).round()),
              ),
              _label(t, 'كارت العدّاد الكبير'),
              ToggleRow(
                label: 'اسم الصلاة بخط الرقعة فوق العدّاد',
                value: w.showDay,
                onChange: (v) => _editW((x) => x.showDay = v),
                t: t,
              ),
              ToggleRow(
                label: 'الأيقونات (المنبه والدبوس)',
                value: w.showIcons,
                onChange: (v) => _editW((x) => x.showIcons = v),
                t: t,
              ),
              _label(t, 'لون كارت العدّاد'),
              swatches(
                widgetBgColors,
                w.markBg,
                (c) => _editW((x) => x.markBg = c),
              ),
              _label(t, 'استدارة كارت العدّاد: ${w.markRadius}'),
              AppSlider(
                t: t,
                value: (w.markRadius / 48).clamp(0.0, 1.0),
                onChanged: (v) =>
                    _editW((x) => x.markRadius = (v * 48).round()),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'لون الخلفية والخط والتمييز والشفافية فوق بيخصوا ويدجت ${_wNames[_wSel]} بس. لو الشفافية صفر، الكارت مش بيرسم أي خلفية والكلام بيبقى أبيض بظل.',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.muted, fontSize: 11),
                ),
              ),
              ],
            ],
          ],
        ),
      ),
    ];
  }

  /// تعديل ثيم واحد: أكسنت وذهبي وخلفية وخط، ومحفوظ على الثيم ده لوحده.
  void _editTheme(AppTheme base, AppTheme t) {
    final st = SettingsStore.current;
    final cur = Map<String, String>.from(st.themeEdits[base.id] ?? {});
    String hexOf(Color c) =>
        '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          void put(String k, String? v) {
            if (v == null) {
              cur.remove(k);
            } else {
              cur[k] = v;
            }
            st.themeEdits[base.id] = Map<String, String>.from(cur);
            SettingsStore.save();
            setS(() {});
          }

          final live = themedTheme(base.id, st.themeEdits);
          Widget block(
            String label,
            String key,
            List<String> colors,
            String now,
          ) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label(t, label),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in colors)
                    _swatch(
                      t,
                      c,
                      c.toUpperCase() == now.toUpperCase(),
                      () => put(key, c),
                    ),
                ],
              ),
            ],
          );
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'تعديل ثيم ${base.name}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: t.text,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'التعديل بيخص الثيم ده لوحده وبيتحفظ بعد ما تقفل التطبيق. باقي الثيمات زي ما هي.',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
                  ),
                  const SizedBox(height: 10),
                  block('لون الأكسنت', 'primary', widgetAccentColors, hexOf(live.primary)),
                  block('الذهبي', 'gold', widgetAccentColors, hexOf(live.gold)),
                  block('الخلفية', 'bg', widgetBgColors, hexOf(live.bgMid)),
                  block('لون الخط', 'text', widgetTextColors, hexOf(live.text)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Chip2(
                          'رجّع الأصلي',
                          t: t,
                          on: false,
                          onTap: () {
                            st.themeEdits.remove(base.id);
                            SettingsStore.save();
                            setS(() {});
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Chip2(
                          'تمام',
                          t: t,
                          on: true,
                          onTap: () => Navigator.of(ctx).pop(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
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
          border: Border.all(
            color: on ? t.gold : t.glassBorder,
            width: on ? 2.5 : 1,
          ),
        ),
        child: on
            ? Center(
                child: AppIcon(
                  'check',
                  size: 15,
                  color: c.computeLuminance() > 0.6
                      ? Colors.black
                      : Colors.white,
                ),
              )
            : null,
      ),
    );
  }

  List<Widget> _more(AppTheme t) {
    return [
      Section('الأذونات', icon: 'lock', t: t),
      Glass(
        t: t,
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => AlarmDoctorScreen(t: t))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: AppIcon('clock', size: 14, color: t.gold),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'تشخيص الأذان',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: t.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'المنبهات المسجّلة في النظام ووقتها، وحالة كل إذن، وتجربة أذان بعد دقيقتين',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: t.muted,
                        fontSize: 11.5,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              AppIcon('chevL', size: 15, color: t.muted),
            ],
          ),
        ),
      ),
      Glass(
        t: t,
        child: Column(
          children: [
            _permRow(
              t,
              'إشعارات الموبايل',
              'من غيرها مفيش أذان ولا إقامة ولا إشعار للتلاوة، حتى لو الصوت نفسه شغال.',
              _notifOk,
              () => Notify.askPermission(),
            ),
            _permRow(
              t,
              'منبهات دقيقة',
              'من غيرها أندرويد بيأخر إشعار الأذان دقيقة أو دقيقتين عشان البطارية.',
              _exactOk,
              () => Notify.askExact(),
            ),
            _permRow(
              t,
              'الشغل في الخلفية',
              'عشان الأذان والتلاوة ما يتقطعوش لما الشاشة تقفل أو التطبيق يتقفل.',
              _powerOk,
              () => requestPowerExemption(),
            ),
          ],
        ),
      ),
      Section('التشغيل في الخلفية', icon: 'settings', t: t),
      Glass(
        t: t,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'خلي التلاوة تكمّل والشاشة مقفولة',
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: t.text,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _powerOk == true
                    ? 'بصيرة مستثناة من توفير الطاقة، فالتلاوة مش هتتقطع لما الشاشة تقفل.'
                    : 'لو الموبايل وفّر الطاقة، ممكن يوقف التلاوة لما الشاشة تقفل. اسمح لبصيرة تشتغل في الخلفية.',
                textAlign: TextAlign.right,
                style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
              ),
              if (_powerOk != true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () async {
                        await requestPowerExemption();
                        final ok = await powerUnrestricted();
                        if (mounted) setState(() => _powerOk = ok);
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        backgroundColor: t.gold.withValues(alpha: 0.12),
                      ),
                      child: Text(
                        'اسمح لبصيرة',
                        style: TextStyle(
                          color: t.gold,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'على هواوي كمان: الإعدادات › البطارية › تشغيل التطبيقات في الخلفية، وخلي «بصيرة» مسموح.',
                textAlign: TextAlign.right,
                style: TextStyle(color: t.muted, fontSize: 11, height: 1.6),
              ),
            ],
          ),
        ),
      ),
      Section('المرشد والصلاحيات', icon: 'info', t: t),
      Glass(
        t: t,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _pill(t, 'افتح المرشد', () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => GuideScreen(
                    t: t,
                    onDone: () => Navigator.of(context).pop(),
                  ),
                ),
              );
            }),
            _pill(
              t,
              'صلاحيات الإشعارات',
              () => showPermissionSheet(context, t),
            ),
            // The one question that settles "the phone blocks it" versus "the app never sent
            // it": post one now and say what happened.
            _pill(t, 'جرّب إشعار دلوقتي', () async {
              final msg = await Notify.testNow();
              if (!mounted) return;
              // شيت مش SnackBar: مفيش Scaffold في هيكل التطبيق، فأي SnackBar بيتكتب
              // ومحدش بيشوفه. الشيت بيبان فوق أي شاشة.
              await showNotifResultSheet(context, t, msg);
              if (mounted) setState(() {});
            }),
          ],
        ),
      ),
      if (Notify.lastError.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
          child: Text(
            'آخر خطأ في الإشعارات: ${Notify.lastError}',
            textDirection: TextDirection.ltr,
            style: TextStyle(color: t.muted, fontSize: 11),
          ),
        ),
      // آخر فشل في بناء الودجت: كان بيحصل في السكوت والودجت يفضل على نص التخطيط
      // الافتراضي، فاللي يشوفه يفتكر إنه تصميم بايظ. السطر بيظهر بس لو فيه فشل فعلًا.
      _WidgetErrorLine(t: t),
      Section('معلومات', icon: 'info', t: t),
      Glass(
        t: t,
        child: Column(
          children: [
            Text(
              'الإصدار $appVersion (كود $appBuild)',
              style: TextStyle(
                color: t.text,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'بصيرة — مواقيت وأذان وورد وأذكار، بتشتغل أوفلاين بالكامل.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.7),
            ),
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
          'صور القراء: مشاري العفاسي (استخدام حر، quranic.ru)، عبد الباسط عبد الصمد ومحمود خليل الحصري ومحمد صديق المنشاوي (ملك عام)، '
          'ماهر المعيقلي (CC BY-SA 3.0)، عبد الرحمن السديس (GODL-India) — كلها عبر ويكيميديا كومنز.\n\n'
          'صورة الخلفية: كثبان مرزوكة، Mustang Joe (CC0).\n\n'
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
              'نسخة من إعداداتك ووردك ومفضلاتك في ملف واحد، تقدر تحفظه في درايف أو واتساب. الملف متشفّر بالباسورد اللي تختاره، ومحدش يفتحه من غيره.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.7),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _pill(t, 'صدّر نسخة', () async {
                  final pass = await showDialog<String>(
                    context: context,
                    builder: (_) => _PassDialog(t: t, export: true),
                  );
                  if (pass == null) return;
                  _say('بجهّز النسخة...');
                  final ok = await exportBackup(pass);
                  if (!mounted) return;
                  _say(
                    ok
                        ? 'النسخة اتجهزت، ومتشفّرة بالباسورد'
                        : 'مش عارف أعمل النسخة، جرّب تاني',
                  );
                }),
                _pill(t, 'استرجع من ملف', () async {
                  final picked = await pickBackupFile();
                  if (!mounted) return;
                  if (picked == null) {
                    _say('الملف ده مش نسخة بصيرة صالحة');
                    return;
                  }
                  String? pass;
                  if (picked.encrypted) {
                    pass = await showDialog<String>(
                      context: context,
                      builder: (_) => _PassDialog(t: t, export: false),
                    );
                    if (pass == null) return;
                  }
                  final ok = await restoreFrom(picked, pass: pass);
                  if (!mounted) return;
                  if (ok) {
                    await SettingsStore.load();
                    if (mounted) setState(() {});
                    _say(
                      'اترجعت. راجع إعداداتك، ولو كنت في مجموعة ادخل بكودها تاني.',
                    );
                  } else {
                    _say(
                      picked.encrypted
                          ? 'الباسورد غلط أو الملف مش سليم'
                          : 'الملف ده مش نسخة بصيرة صالحة',
                    );
                  }
                }),
              ],
            ),
            if (_canImportRn) ...[
              const SizedBox(height: 12),
              Text(
                'لقيت بيانات نسخة بصيرة القديمة على الجهاز (إعداداتك ووردك ومفضلاتك). تقدر تجيبها هنا مرة واحدة.',
                textAlign: TextAlign.right,
                style: TextStyle(color: t.muted, fontSize: 12, height: 1.6),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: _pill(t, 'استرجع بيانات النسخة القديمة', () async {
                  final moved = await migrateFromRn();
                  if (!mounted) return;
                  if (moved > 0) {
                    await SettingsStore.load();
                    if (mounted) {
                      setState(() {
                        _canImportRn = false;
                        _wd = null;
                      });
                    }
                    _say(
                      'اتنقلت بياناتك القديمة. لو حاجة مش ظاهرة، اقفل التطبيق وافتحه تاني.',
                    );
                  } else {
                    _say(
                      'مفيش بيانات قديمة أقدر أجيبها، أو إنها اتجابت قبل كده',
                    );
                    setState(() => _canImportRn = false);
                  }
                }),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'من غير الباسورد مفيش استرجاع، فاحفظه في مكان تعرفه. وبعد الاسترجاع، عضوية المجموعة محتاجة لمسة واحدة: ادخل بكود المجموعة تاني.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _iconChip(
    AppTheme t,
    Settings st,
    String id,
    String label,
    String? asset,
  ) {
    final on = st.iconMode == id;
    return GestureDetector(
      onTap: () => _pickIcon(id),
      child: Container(
        width: 84,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: on ? t.gold : t.glassBorder,
            width: on ? 2 : 1,
          ),
          color: on ? t.gold.withValues(alpha: 0.07) : Colors.transparent,
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                asset!,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                // A missing file shows as a gold tile with the app mark, never an empty box.
                errorBuilder: (c, e, st2) => Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  color: t.gold.withValues(alpha: 0.12),
                  child: AppIcon('sparkles', size: 22, color: t.gold),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: on ? t.text : t.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickIcon(String id) async {
    _commit((s) => s.iconMode = id);
    await syncAppIcon();
    _say(
      id == 'auto'
          ? 'تمام، الأيقونة هتتغير لوحدها مع المناسبات'
          : 'اتغيرت أيقونة التطبيق على الشاشة الرئيسية',
    );
  }

  Widget _pill(AppTheme t, String label, void Function() onTap) =>
      GestureDetector(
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

  void _say(String msg) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      content: Text(
        msg,
        textAlign: TextAlign.right,
        style: const TextStyle(fontSize: 13),
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );

  Widget _label(AppTheme t, String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 8),
    child: Text(
      text,
      textAlign: TextAlign.right,
      style: TextStyle(color: t.muted, fontSize: 13.5),
    ),
  );

  Widget _radioRow(
    AppTheme t,
    bool on,
    String name,
    String sub,
    VoidCallback tap,
  ) {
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
                border: Border.all(
                  color: on ? t.primary : t.glassBorder,
                  width: 1.4,
                ),
              ),
              child: on
                  ? const Center(
                      child: AppIcon(
                        'check',
                        size: 11,
                        color: Colors.white,
                        stroke: 3,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      color: t.text,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (sub.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        sub,
                        textAlign: TextAlign.right,
                        style: TextStyle(color: t.muted, fontSize: 11.5),
                      ),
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

/// A passphrase for the encrypted backup. Nothing is stored: forget it and the file is gone.
class _PassDialog extends StatefulWidget {
  final AppTheme t;
  final bool export;
  const _PassDialog({required this.t, required this.export});

  @override
  State<_PassDialog> createState() => _PassDialogState();
}

class _PassDialogState extends State<_PassDialog> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  void _submit() {
    final pass = _a.text.trim();
    if (pass.length < 6) {
      setState(() => _err = 'الباسورد ٦ حروف على الأقل');
      return;
    }
    if (widget.export && pass != _b.text.trim()) {
      setState(() => _err = 'الباسوردين مش زي بعض');
      return;
    }
    Navigator.of(context).pop(pass);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: t.glassBorder),
        ),
        title: Text(
          'باسورد النسخة',
          style: TextStyle(
            color: t.text,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.export
                  ? 'اختار باسورد للنسخة. من غيره مفيش استرجاع، ومحدش يقدر يفتح الملف.'
                  : 'اكتب الباسورد اللي عملت بيه النسخة.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 13, height: 1.7),
            ),
            const SizedBox(height: 10),
            Text(
              'باسورد النسخة',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _a,
              obscureText: true,
              autofocus: true,
              textDirection: TextDirection.ltr,
              style: TextStyle(color: t.text),
              decoration: InputDecoration(
                hintText: 'الباسورد',
                hintStyle: TextStyle(color: t.muted),
              ),
            ),
            if (widget.export) ...[
              const SizedBox(height: 10),
              Text(
                'تأكيد الباسورد',
                textAlign: TextAlign.right,
                style: TextStyle(color: t.muted, fontSize: 12),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _b,
                obscureText: true,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: t.text),
                decoration: InputDecoration(
                  hintText: 'تأكيد الباسورد',
                  hintStyle: TextStyle(color: t.muted),
                ),
              ),
            ],
            if (_err != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _err!,
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.gold, fontSize: 12),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('إلغاء', style: TextStyle(color: t.muted)),
          ),
          TextButton(
            onPressed: _submit,
            child: Text(
              widget.export ? 'تم' : 'افتح',
              style: TextStyle(color: t.gold),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks for the name shown under the prayer card. An empty name goes back to
/// «موقعك الحالي» (or القاهرة before there is a fix), so nothing is ever invented.
class _CityDialog extends StatefulWidget {
  final AppTheme t;
  final String initial;
  const _CityDialog({required this.t, required this.initial});

  @override
  State<_CityDialog> createState() => _CityDialogState();
}

class _CityDialogState extends State<_CityDialog> {
  late final TextEditingController _c = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: t.glassBorder),
        ),
        title: Text(
          'اسم المدينة',
          style: TextStyle(
            color: t.text,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'الاسم ده بيظهر تحت كارت الصلاة وفي الويدجت. سيبّه فاضي وهو يكتب «موقعك الحالي» لما الموقع يكون متاح.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 13, height: 1.7),
            ),
            const SizedBox(height: 10),
            Text(
              'اسم المكان',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _c,
              autofocus: true,
              textAlign: TextAlign.right,
              style: TextStyle(color: t.text),
              decoration: InputDecoration(
                hintText: 'مثال: طنطا',
                hintStyle: TextStyle(color: t.muted),
                filled: true,
                fillColor: t.glass,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('إلغاء', style: TextStyle(color: t.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_c.text),
            child: Text(
              'حفظ',
              style: TextStyle(color: t.primary, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}


/// سطر «آخر خطأ في الودجت» في الإعدادات، من السجل اللي الجانب الأصلي بيكتبه كل مرة
/// بناء ودجت يقع. مابيظهرش خالص لو مفيش فشل.
class _WidgetErrorLine extends StatefulWidget {
  final AppTheme t;
  const _WidgetErrorLine({required this.t});
  @override
  State<_WidgetErrorLine> createState() => _WidgetErrorLineState();
}

class _WidgetErrorLineState extends State<_WidgetErrorLine> {
  static const _ch = MethodChannel('com.hematechno.baseera/widget');
  String _msg = '';
  String _force = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _forceNow() async {
    try {
      final r = await _ch.invokeMethod<String>('force');
      if (mounted) setState(() => _force = '${r ?? ''}');
    } catch (e) {
      if (mounted) setState(() => _force = 'فشل: $e');
    }
  }

  Future<void> _load() async {
    try {
      final m = await _ch.invokeMethod<Map<Object?, Object?>>('lastError');
      final e = '${m?['error'] ?? ''}';
      if (mounted && e.isNotEmpty) setState(() => _msg = e);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    // سطرين بيقولا كل حاجة عن الودجت: آخر فشل في بنائه، وآخر محاولة كتابة لحمولته
    // واللي الحمولة شايفاه فعلًا (اسم الصلاة الجاية ووقتها وعدد الأوقات).
    final lines = <String>[
      if (_msg.isNotEmpty) 'آخر خطأ في الودجت: $_msg',
      'كتابة بيانات الودجت: ${widgetWriteNote.isEmpty ? 'لسه ما اتكتبتش' : widgetWriteNote}',
      'اللي في الحمولة: ${widgetPayloadNote.isEmpty ? 'فاضية' : widgetPayloadNote}',
      if (_force.isNotEmpty) 'آخر تحديث يدوي: $_force',
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _forceNow,
              child: const Text('حدّث الودجت دلوقتي'),
            ),
          ),
          for (final l in lines)
            Text(
              l,
              textDirection: TextDirection.ltr,
              style: TextStyle(color: widget.t.muted, fontSize: 11, height: 1.7),
            ),
        ],
      ),
    );
  }
}
