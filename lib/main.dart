import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:geolocator/geolocator.dart';

import 'notifications.dart';
import 'screens/azkar.dart';
import 'screens/home.dart';
import 'screens/quran.dart';
import 'screens/settings.dart';
import 'screens/wird.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

const _cairo = (30.0444, 31.2357);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
  ));
  // Nothing here may take the app down: a storage or plugin failure still opens the app.
  try {
    await Store.load();
  } catch (e) {
    debugPrint('store: $e');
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
            const Text('حصل خطأ', style: TextStyle(color: Color(0xFFF4F2EA), fontSize: 18, fontWeight: FontWeight.w700)),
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
  String _note = '';

  double get _lat => Store.settings.lat ?? _cairo.$1;
  double get _lon => Store.settings.lon ?? _cairo.$2;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  Future<void> _boot() async {
    await Notify.askPermission();
    await Notify.askExact();
    await _locate();
  }

  Future<void> _locate() async {
    String note = '';
    try {
      final service = await Geolocator.isLocationServiceEnabled();
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (service && (perm == LocationPermission.whileInUse || perm == LocationPermission.always)) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 15),
          ),
        );
        Store.settings.lat = pos.latitude;
        Store.settings.lon = pos.longitude;
        await Store.saveSettings();
      } else {
        note = Store.settings.lat == null ? 'الموقع غير متاح، تم استخدام القاهرة' : 'آخر موقع محفوظ';
      }
    } catch (e) {
      note = Store.settings.lat == null ? 'الموقع غير متاح، تم استخدام القاهرة' : 'آخر موقع محفوظ';
    }
    if (mounted) setState(() => _note = note);
    await Notify.reschedule(Store.settings, _lat, _lon);
  }

  @override
  Widget build(BuildContext context) {
    final t = themeById(Store.settings.theme);
    final pages = [
      HomeScreen(t: t, lat: _lat, lon: _lon, sourceNote: _note, onThemeChanged: () => setState(() {})),
      QuranScreen(t: t, onChanged: () => setState(() {})),
      WirdScreen(t: t, onChanged: () => setState(() {})),
      AzkarScreen(t: t),
      SettingsScreen(
        t: t,
        lat: _lat,
        lon: _lon,
        onThemeChanged: () => setState(() {}),
        onRelocate: _locate,
      ),
    ];

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'بصيرة',
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(MediaQuery.of(context).textScaler.scale(1).clamp(0.9, 1.15)),
          ),
          child: child ?? const SizedBox(),
        ),
      ),
      home: Scaffold(
        backgroundColor: t.bgTop,
        body: AppBackground(
          t: t,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: IndexedStack(index: _tab, children: pages),
                ),
                Dock(t: t, index: _tab, onTap: (i) => setState(() => _tab = i)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
