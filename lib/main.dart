import 'package:flutter/material.dart';

import 'motion.dart';

import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_icon.dart';
import 'boot.dart';
import 'location.dart';
import 'rn_migrate.dart';
import 'player.dart';
import 'notifications.dart';
import 'adhan_sound.dart';
import 'island.dart';
import 'assistant.dart';
import 'capsule.dart';
import 'tafsir.dart';
import 'remote.dart';
import 'power.dart';
import 'perm_sheet.dart';
import 'screens/guide.dart';
import 'screens/perm_gate.dart';
import 'screens/adhan_screen.dart';
import 'screens/pending.dart';
import 'screens/azkar.dart';
import 'screens/prayer.dart';
import 'screens/quran.dart';
import 'screens/settings_view.dart';
import 'screens/reminders.dart';
import 'screens/tools.dart';
import 'settings.dart';
import 'splash.dart';
import 'theme.dart';
import 'util.dart';
import 'widget_bridge.dart';
import 'reminders_plan.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  // Nothing here may take the app down: a storage or plugin failure still opens the app.
  // First run over the old React Native app: bring his settings, wird and favourites across.
  try {
    if (await isFreshInstall().timeout(bootLimit, onTimeout: () => false)) {
      // الترحيل بيسبق قراءة الإعدادات. لو خد أكتر من السقف بنكمّل فتح التطبيق،
      // بس بنقفل الحفظ لحد ما يخلص، وبعدها بنعيد القراءة — من غير كده الترحيل
      // المتأخر كان ممكن يكتب فوق إعدادات الذاكرة، أو حفظ من الشاشة يكتب فوقه.
      SettingsStore.migrationPending = true;
      final job = migrateFromRn();
      final moved = await job.timeout(bootLimit, onTimeout: () => -1);
      if (moved >= 0) {
        SettingsStore.migrationPending = false;
        if (moved > 0) debugPrint('migrated $moved entries from the old app');
      } else {
        job.then((n) async {
          SettingsStore.migrationPending = false;
          await SettingsStore.load();
          SettingsStore.notifyAll();
          if (n > 0) debugPrint('migrated late $n entries');
        }).catchError((Object e) {
          SettingsStore.migrationPending = false;
          debugPrint('migrate late: $e');
        });
      }
    }
  } catch (e) {
    debugPrint('migrate: $e');
  }
  // الأربعة دول مستقلين عن بعض: بيشتغلوا مع بعض، كل واحد بسقفه، فأسوأ حالة
  // أربع ثواني مش عشرين.
  await bootSteps([
    SettingsStore.load,
    Loc.load,
    initQuranPlayer,
    Notify.init,
  ]);
  ErrorWidget.builder = (d) => _Crash(message: d.exceptionAsString());
  runApp(const BaseeraApp());
}

class _Crash extends StatelessWidget {
  final String message;
  const _Crash({required this.message});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: const Color(0xFF0A0D11),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'حصل خطأ',
              style: TextStyle(
                color: Color(0xFFF4F2EA),
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF9AA3A0), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class BaseeraApp extends StatefulWidget {
  const BaseeraApp({super.key});

  @override
  State<BaseeraApp> createState() => _BaseeraAppState();
}

class _BaseeraAppState extends State<BaseeraApp> {
  int _tab = 0;

  /// The Quran reader takes the whole screen: no dock, no status bar.
  bool _immersive = false;
  // null until the stored flag is read, so the first frame does not flash the app
  // before the guide opens on a fresh install.
  bool? _guideSeen;
  bool? _permOk;
  late AppTheme _t = themedTheme(
    SettingsStore.current.theme,
    SettingsStore.current.themeEdits,
  );

  @override
  void initState() {
    super.initState();
    SettingsStore.addListener((_) => _applyTheme());
    Bus.add(_onBus);
    // The adhan card's tap and the volume-key stop share one handler on the adhan channel.
    AdhanSound.install();
    AdhanSound.onOpen = () {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => AdhanScreen(t: _t, id: 0)),
      );
    };
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  @override
  void dispose() {
    Bus.remove(_onBus);
    super.dispose();
  }

  void _onBus() {
    if (mounted) setState(() {});
  }

  void _applyTheme() {
    final next = themedTheme(
      SettingsStore.current.theme,
      SettingsStore.current.themeEdits,
    );
    // تعديل ألوان الثيم بيخلي الـ id زي ما هو، فالمقارنة بالكائنات مش بالـ id.
    if (mounted) setState(() => _t = next);
  }

  Future<void> _boot() async {
    var seen = true;
    try {
      seen = await guideSeen();
      if (mounted) setState(() => _guideSeen = seen);
    } catch (_) {}
    // The occasion icon follows the Hijri calendar, unless a manual pick is saved.
    try {
      await syncAppIcon();
    } catch (_) {}
    // A fresh install gets the guide first; the permission asks follow it one at a time,
    // and only for whatever is still missing (the sheet itself checks).
    if (seen && mounted) {
      try {
        final n = await Notify.notificationsAllowed();
        final e = await Notify.exactAllowed();
        final p = await powerUnrestricted();
        if (mounted) setState(() => _permOk = n && e && p);
      } catch (_) {}
    }
    // المساعد الصوتي «يا بصيرة» والجزيرة (كبسولة الصلاة فوق الشاشة) اتشالوا من التطبيق:
    // نقفلهم مرة واحدة لو كانوا مفتوحين من نسخة قديمة، ونوقف خدماتهم.
    try {
      final s = SettingsStore.current;
      if (s.wakeOn || s.capsule) {
        s.wakeOn = false;
        s.capsule = false;
        SettingsStore.save();
      }
      await wakeSet(false);
      await capsuleStop();
    } catch (_) {}
    // The dhikr pill lives in a native alarm, so it has to be armed again on every launch.
    try {
      if (SettingsStore.current.islandOn) {
        await Island.schedule(SettingsStore.current.islandMin);
      }
    } catch (_) {}
    // Launched by the adhan notification: that screen is what he came to see.
    try {
      final alarm = await Notify.launchedByAlarm();
      if (alarm != null && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AdhanScreen(t: _t, id: alarm),
            ),
          );
        });
      }
    } catch (_) {}
    try {
      // The tafsir file is parsed once, in the background, so opening a tafsir later does not
      // freeze the sheet.
      WidgetsBinding.instance.addPostFrameCallback((_) => Tafsir.warm());
      // رسايل المستخدمين (الترحيب والإعلانات) بتتقرا في الخلفية، وعمرها ما بتوقف
      // فتح التطبيق: الكاش بيظهر على طول، والتحديث بيمشي لوحده.
      try {
        Remote.refresh();
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          // الكاش الأول: سريع، ومحتاجش نت. الرسالة اللي اتحفظت آخر مرة هي اللي
          // تظهر، ولو مفيش حاجة محفوظة يظهر نص الترحيب اللي جوه التطبيق.
          await Remote.loadCache();
          if (!mounted) return;
          await Remote.maybeShowWelcome(context, _t);
          if (!mounted) return;
          await Remote.maybeShowNote(context, _t);
        });
      } catch (_) {}
      // A fresh Android 13+ install has no notification permission until the app asks. Without
      // this the whole app is silent and looks broken, which is exactly how it looked.
      try {
        if (!await Notify.notificationsAllowed()) await Notify.askPermission();
      } catch (_) {}
      if (await Loc.refresh()) {
        try {
          await Notify.reschedule(
            SettingsStore.current,
            Loc.lat,
            Loc.lon,
            done: await Notify.loadDoneMap(),
          );
        } catch (_) {}
        Bus.fire();
      }
      // المنبهات تتسلّح كل مرة التطبيق يفتح، مش لما شاشة الصلوات تتبني بالصدفة.
      try {
        await refreshAlarmPlan();
      } catch (_) {}
      // والأذكار فوق الشاشة: نفس المشكلة بالظبط — منبه كان بيتسلّح من الإعدادات بس، وأي
      // تحديث للتطبيق بيمسحه ويفضل مفيش حاجة بتظهر.
      try {
        await Island.rearm();
      } catch (_) {}
      // تذكيرات الأذكار المتكررة والذكر الصوتي: كانت مفاتيح بتتحفظ ومحدش بيجدولها.
      try {
        await armReminders();
      } catch (_) {}
      // الجزيرة: لو مفتوحة، لازم ترجع تشتغل مع كل فتحة للتطبيق (الخدمة بتقف مع الريستارت).
      try {
        if (SettingsStore.current.capsule) {
          await capsuleStart(tint: SettingsStore.current.capsuleTint);
        }
      } catch (_) {}
    } catch (_) {}
  }

  static const _tabs = <({String id, String label, String icon})>[
    (id: 'prayer', label: 'الصلوات', icon: 'mosque'),
    (id: 'quran', label: 'القرآن', icon: 'book'),
    (id: 'azkar', label: 'الأذكار', icon: 'heart'),
    (id: 'tools', label: 'أدوات', icon: 'compass'),
    (id: 'reminders', label: 'المنبهات', icon: 'bell'),
    (id: 'settings', label: 'الإعدادات', icon: 'settings'),
  ];

  void _setImmersive(bool on) {
    if (on == _immersive) return;
    setState(() => _immersive = on);
    SystemChrome.setEnabledSystemUIMode(
      on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  Widget _screen() {
    final t = _t;
    switch (_tabs[_tab].id) {
      case 'tools':
        return ToolsScreen(t: t);
      case 'reminders':
        return RemindersScreen(t: t);
      case 'quran':
        return QuranTab(t: t, onImmersive: _setImmersive);
      case 'azkar':
        return AzkarScreen(t: t);
      case 'settings':
        return SettingsView(t: t);
      default:
        return PrayerScreen(t: t);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'بصيرة',
      theme: ThemeData(
        fontFamily: 'UI',
        useMaterial3: true,
        brightness: t.light ? Brightness.light : Brightness.dark,
        scaffoldBackgroundColor: t.bgTop,
        splashFactory: NoSplash.splashFactory,
      ),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle(
            // Every Text in the app draws in the app's own font (IBM Plex Sans Arabic),
            // the same face the old build used.
            style: TextStyle(
              fontFamily: 'UI',
              // Amiri carries the glyphs IBM Plex Sans Arabic has no codepoint for, ﷺ above all.
              fontFamilyFallback: const ['Amiri'],
              color: t.text,
              fontSize: 14,
            ),
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1)),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
      // Scaffold شفاف حوالين الشاشة كلها: من غيره مفيش مكان للـSnackBar، فكل رسالة
      // «تم الحفظ» أو «تم النسخ» كانت بتتبعت ومحدش شايفها. المستخدم وافق على الفرق البسيط
      // في درجة الخلفية مقابل إن التأكيدات ترجع.
      home: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        body: AppBackground(
          t: t,
          child: Builder(
            builder: (ctx) {
              final firstRun = _guideSeen == false;
              final gated = _guideSeen == true && _permOk == false;
              final Widget body = _guideSeen == null
                  ? BaseeraSplash(t: t)
                  : firstRun
                  ? GuideScreen(
                      t: t,
                      onDone: () async {
                        await setGuideSeen();
                        if (!mounted) return;
                        setState(() {
                          _guideSeen = true;
                          _tab = 0;
                        });
                        // The gate that follows owns the permission asks now.
                        try {
                          final n = await Notify.notificationsAllowed();
                          final e = await Notify.exactAllowed();
                          final p = await powerUnrestricted();
                          if (mounted) setState(() => _permOk = n && e && p);
                        } catch (_) {}
                      },
                    )
                  : gated
                  ? PermGate(t: t, onDone: () => setState(() => _permOk = true))
                  : _screen();
              return PopScope(
                // Back on a sub-tab returns to الصلوات first; back there leaves the app.
                // The guide and the permission gate are setup screens: back does not skip them.
                canPop: _tab == 0 && !firstRun && !gated && !_immersive,
                onPopInvokedWithResult: (didPop, _) {
                  if (didPop || firstRun || gated) return;
                  setState(() => _tab = 0);
                },
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: AnimatedSwitcher(
                        duration: reduceMotion(ctx)
                            ? Duration.zero
                            : const Duration(milliseconds: 240),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.012),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: KeyedSubtree(
                          // Distinct keys per state: AnimatedSwitcher only swaps the child when
                          // the key changes, so boot / guide / tab each get their own.
                          key: ValueKey(
                            _guideSeen == null
                                ? 'boot'
                                : _guideSeen == false
                                ? 'guide'
                                : gated
                                ? 'gate'
                                : 'tab-$_tab',
                          ),
                          child: body,
                        ),
                      ),
                    ),
                    // A soft floor behind the dock: whatever scrolls under it fades out instead
                    // of showing through the bar or leaking past its bottom edge.
                    if (!firstRun && !gated && !_immersive)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: IgnorePointer(
                          child: Container(
                            height:
                                ds.bar +
                                30 +
                                MediaQuery.of(context).padding.bottom,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  t.bgBottom.withValues(alpha: 0),
                                  t.bgBottom,
                                ],
                                stops: const [0, 0.62],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (!firstRun && !gated && !_immersive)
                      Dock(
                        items: _tabs,
                        index: _tab,
                        t: t,
                        onTap: (i) {
                          setState(() => _tab = i);
                          // Leaving the Quran tab always gives the shell its bars back.
                          if (_immersive) _setImmersive(false);
                        },
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
