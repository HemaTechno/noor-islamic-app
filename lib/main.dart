import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'location.dart';
import 'rn_migrate.dart';
import 'player.dart';
import 'notifications.dart';
import 'screens/guide.dart';
import 'screens/pending.dart';
import 'screens/azkar.dart';
import 'screens/prayer.dart';
import 'screens/quran.dart';
import 'screens/settings_view.dart';
import 'screens/reminders.dart';
import 'screens/tools.dart';
import 'settings.dart';
import 'theme.dart';
import 'util.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
  ));
  // Nothing here may take the app down: a storage or plugin failure still opens the app.
  // First run over the old React Native app: bring his settings, wird and favourites across.
  try {
    if (await isFreshInstall()) {
      final moved = await migrateFromRn();
      if (moved > 0) debugPrint('migrated $moved entries from the old app');
    }
  } catch (e) {
    debugPrint('migrate: $e');
  }
  try {
    await SettingsStore.load();
  } catch (e) {
    debugPrint('settings: $e');
  }
  try {
    await Loc.load();
  } catch (e) {
    debugPrint('loc: $e');
  }
  try {
    await initQuranPlayer();
  } catch (e) {
    debugPrint('player: $e');
  }
  try {
    await Notify.init();
  } catch (e) {
    debugPrint('notify: $e');
  }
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
            const Text('حصل خطأ',
                style: TextStyle(color: Color(0xFFF4F2EA), fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF9AA3A0), fontSize: 12)),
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
  bool _guideSeen = true;
  late AppTheme _t = themeById(SettingsStore.current.theme);

  @override
  void initState() {
    super.initState();
    SettingsStore.addListener((_) => _applyTheme());
    Bus.add(_onBus);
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
    final next = themeById(SettingsStore.current.theme);
    if (next.id != _t.id && mounted) setState(() => _t = next);
  }

  Future<void> _boot() async {
    try {
      final seen = await guideSeen();
      if (mounted) setState(() => _guideSeen = seen);
    } catch (_) {}
    try {
      await Notify.askPermission();
      await Notify.askExact();
    } catch (_) {}
    try {
      if (await Loc.refresh()) {
        try {
          await Notify.reschedule(SettingsStore.current, Loc.lat, Loc.lon);
        } catch (_) {}
        Bus.fire();
      }
    } catch (_) {}
  }

  static const _tabs = <({String id, String label, String icon})>[
    (id: 'prayer', label: 'الصلوات', icon: 'mosque'),
    (id: 'quran', label: 'القرآن', icon: 'book'),
    (id: 'azkar', label: 'الأذكار', icon: 'heart'),
    (id: 'tools', label: 'أدوات', icon: 'compass'),
    (id: 'reminders', label: 'المنبهات', icon: 'bell'),
    (id: 'settings', label: 'الإعدادات', icon: 'settings'),
    (id: 'guide', label: 'مرشد', icon: 'info'),
  ];

  Widget _screen() {
    final t = _t;
    switch (_tabs[_tab].id) {
      case 'tools':
        return ToolsScreen(t: t);
      case 'reminders':
        return RemindersScreen(t: t);
      case 'guide':
        return GuideScreen(t: t, onDone: () => setState(() {
              _guideSeen = true;
              _tab = 0;
            }));
      case 'quran':
        return QuranTab(t: t);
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
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1)),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
      home: AppBackground(
        t: t,
        child: Stack(
          children: [
            Positioned.fill(child: _screen()),
            Dock(
              items: _tabs,
              index: _tab,
              t: t,
              badgeOnGuide: !_guideSeen,
              onTap: (i) => setState(() => _tab = i),
            ),
          ],
        ),
      ),
    );
  }
}
