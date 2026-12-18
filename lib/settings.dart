import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import './clock.dart';

/// Same settings model as the app on `main` (src/settings.ts), field for field, so a
/// settings file from the old app keeps every choice. Storage is plain SharedPreferences:
/// no Keystore, no encryption (that is what froze the old build on Huawei).
const prayerKeys = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
const fardKeys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

const dhikrClips = [
  {'id': 'salli', 'text': 'صلِّ على محمد', 'clip': 'dhikr_1'},
  {'id': 'tasbih', 'text': 'سبحان الله والحمد لله والله أكبر', 'clip': 'dhikr_2'},
  {'id': 'zikr3', 'text': 'إن الله وملائكته يصلون على النبي', 'clip': 'dhikr_3'},
];

class CustomSound {
  String id;
  String label;
  String uri;
  CustomSound({required this.id, required this.label, required this.uri});
  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'uri': uri};
  factory CustomSound.fromJson(Map<String, dynamic> j) =>
      CustomSound(id: '${j['id']}', label: '${j['label']}', uri: '${j['uri']}');
}

class DhikrAudioItem {
  String id;
  bool on;
  int everyMin;
  bool loud;
  DhikrAudioItem({required this.id, required this.on, required this.everyMin, required this.loud});
  Map<String, dynamic> toJson() => {'id': id, 'on': on, 'everyMin': everyMin, 'loud': loud};
  factory DhikrAudioItem.fromJson(Map<String, dynamic> j) => DhikrAudioItem(
        id: '${j['id']}',
        on: j['on'] == true,
        everyMin: _i(j['everyMin'], 60),
        loud: j['loud'] == true,
      );
}

class WidgetCfg {
  String bg;
  int alpha;
  int radius;
  String text;
  String accent;
  bool showCity;
  bool showWeather;
  bool showHijri;
  String? photo;
  double photoZoom;
  double photoX;
  double photoY;
  String iconStyle; // accent | text | none
  bool auto;
  String font; // almarai | ruqaa | amiri
  bool showGreg;
  bool showIcons;
  bool countdown;
  bool highlight;
  String iconTint;
  String prayBg;
  int prayRadius;
  String markBg;
  int markRadius;
  bool showDay;
  Map<String, bool> rowOn;
  // بطاقة بصيرة (ويدجت Roofa-style): نمط اليوم والمواقيت والسطر العلوي والحبر والكارت
  String roofaDay;      // kashida | plain
  String roofaPrayer;   // pill | accent | none
  String roofaTop;      // both | greg | hijri | none
  String roofaAccent;
  bool roofaCard;
  int roofaRadius;
  String roofaInk;      // auto | white | dark

  WidgetCfg({
    this.bg = '#0F1D3A',
    this.alpha = 235,
    this.radius = 28,
    this.text = '#FFFFFF',
    this.accent = '#D9B36A',
    this.showCity = true,
    this.showWeather = true,
    this.showHijri = true,
    this.photo,
    this.photoZoom = 1,
    this.photoX = 0,
    this.photoY = 0,
    this.iconStyle = 'accent',
    this.auto = true,
    this.font = 'almarai',
    this.showGreg = true,
    this.showIcons = true,
    this.countdown = true,
    this.highlight = true,
    this.iconTint = '',
    this.prayBg = '#0B0B0E',
    this.prayRadius = 36,
    this.markBg = '#1B3560',
    this.markRadius = 34,
    this.showDay = true,
    Map<String, bool>? rowOn,
    this.roofaDay = 'kashida',
    this.roofaPrayer = 'pill',
    this.roofaTop = 'both',
    this.roofaAccent = '#F2564B',
    this.roofaCard = false,
    this.roofaRadius = 26,
    this.roofaInk = 'auto',
  }) : rowOn = rowOn ?? {'fajr': true, 'dhuhr': true, 'asr': true, 'maghrib': true, 'isha': true};

  Map<String, dynamic> toJson() => {
        'bg': bg, 'alpha': alpha, 'radius': radius, 'text': text, 'accent': accent,
        'showCity': showCity, 'showWeather': showWeather, 'showHijri': showHijri,
        'photo': photo, 'photoZoom': photoZoom, 'photoX': photoX, 'photoY': photoY,
        'iconStyle': iconStyle, 'auto': auto, 'font': font, 'showGreg': showGreg,
        'showIcons': showIcons, 'countdown': countdown, 'highlight': highlight,
        'iconTint': iconTint, 'prayBg': prayBg, 'prayRadius': prayRadius,
        'markBg': markBg, 'markRadius': markRadius, 'showDay': showDay, 'rowOn': rowOn,
        'roofaDay': roofaDay, 'roofaPrayer': roofaPrayer, 'roofaTop': roofaTop,
        'roofaAccent': roofaAccent, 'roofaCard': roofaCard, 'roofaRadius': roofaRadius,
        'roofaInk': roofaInk,
      };

  factory WidgetCfg.fromJson(Map<String, dynamic> j) {
    final d = WidgetCfg();
    return WidgetCfg(
      bg: _s(j['bg'], d.bg),
      alpha: _i(j['alpha'], d.alpha),
      radius: _i(j['radius'], d.radius),
      text: _s(j['text'], d.text),
      accent: _s(j['accent'], d.accent),
      showCity: _b(j['showCity'], d.showCity),
      showWeather: _b(j['showWeather'], d.showWeather),
      showHijri: _b(j['showHijri'], d.showHijri),
      photo: j['photo'] is String ? j['photo'] as String : null,
      photoZoom: _d(j['photoZoom'], 1),
      photoX: _d(j['photoX'], 0),
      photoY: _d(j['photoY'], 0),
      iconStyle: _s(j['iconStyle'], d.iconStyle),
      auto: _b(j['auto'], d.auto),
      font: _s(j['font'], d.font),
      showGreg: _b(j['showGreg'], d.showGreg),
      showIcons: _b(j['showIcons'], d.showIcons),
      countdown: _b(j['countdown'], d.countdown),
      highlight: _b(j['highlight'], d.highlight),
      iconTint: _s(j['iconTint'], ''),
      prayBg: _s(j['prayBg'], d.prayBg),
      prayRadius: _i(j['prayRadius'], d.prayRadius),
      markBg: _s(j['markBg'], d.markBg),
      markRadius: _i(j['markRadius'], d.markRadius),
      showDay: _b(j['showDay'], d.showDay),
      roofaDay: _s(j['roofaDay'], d.roofaDay),
      roofaPrayer: _s(j['roofaPrayer'], d.roofaPrayer),
      roofaTop: _s(j['roofaTop'], d.roofaTop),
      roofaAccent: _s(j['roofaAccent'], d.roofaAccent),
      roofaCard: _b(j['roofaCard'], d.roofaCard),
      roofaRadius: _i(j['roofaRadius'], d.roofaRadius),
      roofaInk: _s(j['roofaInk'], d.roofaInk),
      rowOn: j['rowOn'] is Map
          ? {
              for (final k in fardKeys)
                k: _b((j['rowOn'] as Map)[k], true),
            }
          : null,
    );
  }
}

class SalawatReminder {
  bool on;
  int everyMin;
  int from;
  int to;
  SalawatReminder({required this.on, required this.everyMin, required this.from, required this.to});
  Map<String, dynamic> toJson() => {'on': on, 'everyMin': everyMin, 'from': from, 'to': to};
  factory SalawatReminder.fromJson(Map<String, dynamic> j, SalawatReminder d) => SalawatReminder(
        on: _b(j['on'], d.on),
        everyMin: _i(j['everyMin'], d.everyMin),
        from: _i(j['from'], d.from),
        to: _i(j['to'], d.to),
      );
}

class ClockReminder {
  bool on;
  int hour;
  int minute;
  ClockReminder({required this.on, required this.hour, required this.minute});
  Map<String, dynamic> toJson() => {'on': on, 'hour': hour, 'minute': minute};
  factory ClockReminder.fromJson(Map<String, dynamic> j, ClockReminder d) =>
      ClockReminder(on: _b(j['on'], d.on), hour: _i(j['hour'], d.hour), minute: _i(j['minute'], d.minute));
}

class IntervalReminder {
  bool on;
  int everyMin;
  IntervalReminder({required this.on, required this.everyMin});
  Map<String, dynamic> toJson() => {'on': on, 'everyMin': everyMin};
  factory IntervalReminder.fromJson(Map<String, dynamic> j, IntervalReminder d) =>
      IntervalReminder(on: _b(j['on'], d.on), everyMin: _i(j['everyMin'], d.everyMin));
}

class Reminders {
  SalawatReminder salawat;
  ClockReminder morning;
  ClockReminder evening;
  ClockReminder sleep;
  ClockReminder kahf;
  ClockReminder khatma;
  ClockReminder wird;
  IntervalReminder istighfar;
  bool sunnahFast;

  Reminders({
    SalawatReminder? salawat,
    ClockReminder? morning,
    ClockReminder? evening,
    ClockReminder? sleep,
    ClockReminder? kahf,
    ClockReminder? khatma,
    ClockReminder? wird,
    IntervalReminder? istighfar,
    this.sunnahFast = true,
  })  : salawat = salawat ?? SalawatReminder(on: false, everyMin: 60, from: 8, to: 22),
        morning = morning ?? ClockReminder(on: true, hour: 5, minute: 30),
        evening = evening ?? ClockReminder(on: true, hour: 17, minute: 0),
        sleep = sleep ?? ClockReminder(on: false, hour: 22, minute: 30),
        kahf = kahf ?? ClockReminder(on: true, hour: 10, minute: 0),
        khatma = khatma ?? ClockReminder(on: false, hour: 20, minute: 0),
        wird = wird ?? ClockReminder(on: true, hour: 21, minute: 0),
        istighfar = istighfar ?? IntervalReminder(on: false, everyMin: 120);

  Map<String, dynamic> toJson() => {
        'salawat': salawat.toJson(),
        'morning': morning.toJson(),
        'evening': evening.toJson(),
        'sleep': sleep.toJson(),
        'kahf': kahf.toJson(),
        'khatma': khatma.toJson(),
        'wird': wird.toJson(),
        'istighfar': istighfar.toJson(),
        'sunnahFast': sunnahFast,
      };

  factory Reminders.fromJson(Map<String, dynamic> j) {
    final d = Reminders();
    Map<String, dynamic> m(String k) => j[k] is Map ? Map<String, dynamic>.from(j[k] as Map) : {};
    return Reminders(
      salawat: SalawatReminder.fromJson(m('salawat'), d.salawat),
      morning: ClockReminder.fromJson(m('morning'), d.morning),
      evening: ClockReminder.fromJson(m('evening'), d.evening),
      sleep: ClockReminder.fromJson(m('sleep'), d.sleep),
      kahf: ClockReminder.fromJson(m('kahf'), d.kahf),
      khatma: ClockReminder.fromJson(m('khatma'), d.khatma),
      wird: ClockReminder.fromJson(m('wird'), d.wird),
      istighfar: IntervalReminder.fromJson(m('istighfar'), d.istighfar),
      sunnahFast: _b(j['sunnahFast'], d.sunnahFast),
    );
  }
}

String _s(Object? v, String d) => v is String ? v : d;
int _i(Object? v, int d) => v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? d : d);
double _d(Object? v, double d) => v is num ? v.toDouble() : d;
bool _b(Object? v, bool d) => v is bool ? v : d;

class Settings {
  String theme = 'nest';
  String homeShape = 'ring'; // ring | list | rail | board | split
  /// auto | default | ramadan | fitr | adha — which launcher icon is enabled.
  String iconMode = 'auto';
  List<CustomSound> customSounds = [];
  /// تعديل الهجري بالأيام: -٢..+٢، زي ما المسجد أو التقويم الرسمي عند الناس.
  int hijriShift = 0;
  String method = 'Egyptian';
  String madhab = 'shafi';
  Map<String, int> adjust = {for (final k in prayerKeys) k: 0};
  Map<String, bool> alert = {
    'fajr': true, 'sunrise': false, 'dhuhr': true, 'asr': true, 'maghrib': true, 'isha': true,
  };
  Map<String, String> sound = {
    'fajr': 'adhan_9', 'sunrise': 'default', 'dhuhr': 'adhan_9',
    'asr': 'adhan_9', 'maghrib': 'adhan_9', 'isha': 'adhan_9',
  };
  int preMin = 0;
  /// The adhan's own level inside the app, 0-100. The app plays the recording itself, so this
  /// is the real level and not the phone's alarm volume.
  int adhanVol = 80;
  /// Start quiet and rise over the first two seconds, so the adhan does not slam in.
  bool adhanFade = true;
  bool iqamaSound = true;
  /// The owner's own alert tone for iqama time. iqama_1.mp3 stays as the alternative.
  bool iqamaTone = true;

  /// The dhikr pill over other apps, and how often it comes up.
  bool islandOn = false;
  /// الجزيرة: كبسولة الصلاة الجاية فوق الشاشة (نافذة فوق التطبيقات).
  bool capsule = false;
  /// لون الكبسولة: فهرس في capsuleTints.
  int capsuleTint = 0;
  /// «يا بصيرة» اللي بيسمع في الخلفية.
  bool wakeOn = false;
  /// صحاب الاستريك: كل عنصر «الاسم|أيام-أفضل».
  List<String> streakFriends = [];
  int islandMin = 30;
  bool iqamaOn = true;
  Map<String, int> iqamaMins = {'fajr': 20, 'dhuhr': 15, 'asr': 15, 'maghrib': 10, 'isha': 15};
  bool statusNotif = true;
  bool alertsOn = true;
  /// A short tone when a prayer is marked as prayed. On unless he turns it off.
  bool doneSound = true;
  String cityLang = 'ar';
  bool lock = false;
  int lockMin = 10;
  int lockSnooze = 2;
  List<DhikrAudioItem> dhikrAudio = [
    for (final c in dhikrClips) DhikrAudioItem(id: c['id']!, on: false, everyMin: 60, loud: false),
  ];
  bool nudge = true;
  bool dndBypass = true;
  /// تعديلات الشخص على ثيم معيّن: مفتاح الثيم ثم {primary|gold|bg|text: #hex}.
  Map<String, Map<String, String>> themeEdits = {};
  WidgetCfg widget = WidgetCfg();
  /// ستايل مستقل لكل ويدجت: «all» (الشاملة) هو [widget] نفسه، والتلات التانية
  /// بيبدأوا ناسخين منه، ولحد ما الشخص يعدّل ويدجت لوحده بيفضل شايف الستايل العام.
  Map<String, WidgetCfg> widgetStyles = {};
  Reminders reminders = Reminders();

  /// ستايل ويدجت معيّن من غير ما ينشئ حاجة. ويدجت الآية له شكل افتراضي
  /// قريب من تصميمه المعتمد (أسود مزرق، ذهبي) لحد ما الشخص يعدّله.
  WidgetCfg widgetStyleFor(String id) {
    if (id == 'all') return widget;
    final own = widgetStyles[id];
    if (own != null) return own;
    if (id == 'ayah') {
      return WidgetCfg.fromJson(widget.toJson())
        ..bg = '#0C1216'
        ..alpha = 204
        ..radius = 22
        ..accent = '#D9B36A'
        ..text = '#F4F2EA';
    }
    if (id == 'glass') {
      return WidgetCfg.fromJson(widget.toJson())
        ..bg = '#141A20'
        ..alpha = 218
        ..radius = 26
        ..accent = '#D9B36A'
        ..text = '#F4F2EA';
    }
    return widget;
  }

  void setWidgetStyle(String id, WidgetCfg c) {
    if (id == 'all') {
      widget = c;
    } else {
      widgetStyles[id] = c;
    }
  }

  Map<String, dynamic> toJson() => {
        'theme': theme, 'homeShape': homeShape, 'iconMode': iconMode,
        'customSounds': [for (final c in customSounds) c.toJson()],
        'hijriShift': hijriShift,
        'method': method, 'madhab': madhab, 'adjust': adjust, 'alert': alert, 'sound': sound,
        'preMin': preMin, 'adhanVol': adhanVol, 'adhanFade': adhanFade, 'iqamaSound': iqamaSound, 'iqamaTone': iqamaTone, 'islandOn': islandOn, 'capsule': capsule, 'capsuleTint': capsuleTint, 'wakeOn': wakeOn, 'streakFriends': streakFriends, 'islandMin': islandMin, 'iqamaOn': iqamaOn, 'iqamaMins': iqamaMins,
        'statusNotif': statusNotif, 'alertsOn': alertsOn, 'doneSound': doneSound, 'cityLang': cityLang,
        'lock': lock, 'lockMin': lockMin, 'lockSnooze': lockSnooze,
        'dhikrAudio': [for (final d in dhikrAudio) d.toJson()],
        'nudge': nudge, 'dndBypass': dndBypass,
        'themeEdits': {
          for (final e in themeEdits.entries) e.key: Map<String, String>.from(e.value),
        },
        'widget': widget.toJson(),
        'widgetStyles': {for (final e in widgetStyles.entries) e.key: e.value.toJson()},
        'reminders': reminders.toJson(),
      };

  static Settings fromJson(Map<String, dynamic> j) {
    final d = Settings();
    final s = Settings();
    s.theme = _s(j['theme'], d.theme);
    s.homeShape = _s(j['homeShape'], d.homeShape);
    s.iconMode = _s(j['iconMode'], d.iconMode);
    if (j['customSounds'] is List) {
      s.customSounds = [
        for (final e in (j['customSounds'] as List))
          if (e is Map) CustomSound.fromJson(Map<String, dynamic>.from(e)),
      ];
    }
    s.method = _s(j['method'], d.method);
    s.hijriShift = _i(j['hijriShift'], d.hijriShift);
    s.madhab = _s(j['madhab'], d.madhab);
    if (j['adjust'] is Map) {
      for (final k in prayerKeys) {
        s.adjust[k] = _i((j['adjust'] as Map)[k], 0);
      }
    }
    if (j['alert'] is Map) {
      for (final k in prayerKeys) {
        s.alert[k] = _b((j['alert'] as Map)[k], d.alert[k]!);
      }
    }
    if (j['sound'] is Map) {
      for (final k in prayerKeys) {
        s.sound[k] = _s((j['sound'] as Map)[k], d.sound[k]!);
      }
    }
    s.preMin = _i(j['preMin'], d.preMin);
    s.adhanVol = _i(j['adhanVol'], d.adhanVol);
    s.adhanFade = _b(j['adhanFade'], d.adhanFade);
    s.iqamaSound = _b(j['iqamaSound'], d.iqamaSound);
    s.iqamaTone = _b(j['iqamaTone'], d.iqamaTone);
    s.islandOn = _b(j['islandOn'], d.islandOn);
    s.capsule = _b(j['capsule'], d.capsule);
    s.capsuleTint = _i(j['capsuleTint'], d.capsuleTint);
    s.wakeOn = _b(j['wakeOn'], d.wakeOn);
    s.streakFriends = (j['streakFriends'] is List)
        ? [for (final e in (j['streakFriends'] as List)) '$e']
        : <String>[];
    s.islandMin = _i(j['islandMin'], d.islandMin);
    s.iqamaOn = _b(j['iqamaOn'], d.iqamaOn);
    if (j['iqamaMins'] is Map) {
      for (final k in fardKeys) {
        s.iqamaMins[k] = _i((j['iqamaMins'] as Map)[k], d.iqamaMins[k]!);
      }
    }
    s.statusNotif = _b(j['statusNotif'], d.statusNotif);
    s.alertsOn = _b(j['alertsOn'], d.alertsOn);
    s.doneSound = _b(j['doneSound'], d.doneSound);
    s.cityLang = _s(j['cityLang'], d.cityLang);
    s.lock = _b(j['lock'], d.lock);
    s.lockMin = _i(j['lockMin'], d.lockMin);
    s.lockSnooze = _i(j['lockSnooze'], d.lockSnooze);
    if (j['dhikrAudio'] is List) {
      final byId = {for (final e in (j['dhikrAudio'] as List)) if (e is Map) '${e['id']}': e};
      s.dhikrAudio = [
        for (final c in dhikrClips)
          byId[c['id']] is Map
              ? DhikrAudioItem.fromJson(Map<String, dynamic>.from(byId[c['id']] as Map))
              : DhikrAudioItem(id: c['id']!, on: false, everyMin: 60, loud: false),
      ];
    }
    s.nudge = _b(j['nudge'], d.nudge);
    s.dndBypass = _b(j['dndBypass'], d.dndBypass);
    if (j['themeEdits'] is Map) {
      for (final e in (j['themeEdits'] as Map).entries) {
        if (e.value is Map) {
          s.themeEdits['${e.key}'] = {
            for (final kv in (e.value as Map).entries)
              '${kv.key}': '${kv.value}',
          };
        }
      }
    }
    if (j['widget'] is Map) s.widget = WidgetCfg.fromJson(Map<String, dynamic>.from(j['widget'] as Map));
    if (j['widgetStyles'] is Map) {
      for (final e in (j['widgetStyles'] as Map).entries) {
        if (e.value is Map) {
          s.widgetStyles['${e.key}'] =
              WidgetCfg.fromJson(Map<String, dynamic>.from(e.value as Map));
        }
      }
    }
    if (j['reminders'] is Map) s.reminders = Reminders.fromJson(Map<String, dynamic>.from(j['reminders'] as Map));
    return s;
  }
}

/// Same keys as the old app: the main copy, a mirror, and a "we really saved" stamp.
const _key = 'settings-v4';
const _mirror = 'settings-mirror-v1';
const _savedAt = 'settings-saved-at';
const _quarantine = 'settings-quarantine';

class SettingsStore {
  static Settings current = Settings();
  static final List<void Function(Settings)> _listeners = [];

  static void addListener(void Function(Settings) l) => _listeners.add(l);

  /// الترحيل من النسخة القديمة لسه بيجري. لحد ما يخلص ممنوع نحفظ:
  /// الحفظ في اللحظة دي بيكتب الإعدادات القديمة اللي في الذاكرة فوق اللي الترحيل كتبه،
  /// وده كان ممكن يضيّع بياناته.
  static bool migrationPending = false;

  static void notifyAll() {
    for (final l in List.of(_listeners)) {
      l(current);
    }
  }

  static Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    String? raw;
    try {
      raw = sp.getString(_key);
    } catch (_) {}
    raw ??= sp.getString(_mirror);
    Map<String, dynamic>? parsed;
    if (raw != null) {
      try {
        parsed = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {
        try {
          await sp.setString(_quarantine, raw);
        } catch (_) {}
        try {
          final m = sp.getString(_mirror);
          if (m != null) parsed = jsonDecode(m) as Map<String, dynamic>;
        } catch (_) {}
      }
    }
    current = parsed == null ? Settings() : Settings.fromJson(parsed);
  }

  static Future<void> save() async {
    if (migrationPending) return;
    final sp = await SharedPreferences.getInstance();
    final json = jsonEncode(current.toJson());
    try {
      await sp.setString(_key, json);
      await sp.setString(_mirror, json);
      await sp.setString(_savedAt, '${clockNow().millisecondsSinceEpoch}');
    } catch (_) {}
    for (final l in List.of(_listeners)) {
      l(current);
    }
  }

  /// True when this install really holds saved settings (tells a new phone from an unreadable one).
  static Future<bool> hasSavedData() async {
    final sp = await SharedPreferences.getInstance();
    try {
      if (sp.getString(_savedAt) != null) return true;
      return sp.getString(_key) != null || sp.getString(_mirror) != null;
    } catch (_) {
      return false;
    }
  }
}

/// Convenience used everywhere in the screens.
Settings get S => SettingsStore.current;
