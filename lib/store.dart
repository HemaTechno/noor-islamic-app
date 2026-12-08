import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const prayerKeys = <String>['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];

const prayerNames = <String, String>{
  'fajr': 'الفجر',
  'sunrise': 'الشروق',
  'dhuhr': 'الظهر',
  'asr': 'العصر',
  'maghrib': 'المغرب',
  'isha': 'العشاء',
};

const methods = <MapEntry<String, String>>[
  MapEntry('Egyptian', 'الهيئة المصرية العامة للمساحة'),
  MapEntry('MuslimWorldLeague', 'رابطة العالم الإسلامي'),
  MapEntry('UmmAlQura', 'أم القرى (مكة)'),
  MapEntry('Karachi', 'جامعة العلوم الإسلامية كراتشي'),
  MapEntry('Dubai', 'دبي'),
  MapEntry('Qatar', 'قطر'),
  MapEntry('Kuwait', 'الكويت'),
  MapEntry('NorthAmerica', 'أمريكا الشمالية (ISNA)'),
  MapEntry('Turkey', 'تركيا (ديانت)'),
  MapEntry('Singapore', 'سنغافورة'),
  MapEntry('MoonsightingCommittee', 'لجنة رؤية الهلال'),
];

/// Plain local storage. No encryption, no Keystore, no network: the whole app works offline.
class Settings {
  String theme;
  String method;
  String madhab;
  Map<String, int> adjust;
  Map<String, bool> alert;
  bool alertsOn;
  int preMin;
  String adhanSound;
  String reciter;
  double? lat;
  double? lon;
  String city;

  Settings({
    this.theme = 'nest',
    this.method = 'Egyptian',
    this.madhab = 'shafi',
    Map<String, int>? adjust,
    Map<String, bool>? alert,
    this.alertsOn = true,
    this.preMin = 0,
    this.adhanSound = 'adhan_9',
    this.reciter = 'ar.alafasy',
    this.lat,
    this.lon,
    this.city = '',
  })  : adjust = adjust ?? {for (final k in prayerKeys) k: 0},
        alert = alert ?? {'fajr': true, 'sunrise': false, 'dhuhr': true, 'asr': true, 'maghrib': true, 'isha': true};

  Map<String, dynamic> toJson() => {
        'theme': theme,
        'method': method,
        'madhab': madhab,
        'adjust': adjust,
        'alert': alert,
        'alertsOn': alertsOn,
        'preMin': preMin,
        'adhanSound': adhanSound,
        'reciter': reciter,
        'lat': lat,
        'lon': lon,
        'city': city,
      };

  static Settings fromJson(Map<String, dynamic> j) {
    final s = Settings();
    s.theme = j['theme'] as String? ?? s.theme;
    s.method = j['method'] as String? ?? s.method;
    s.madhab = j['madhab'] as String? ?? s.madhab;
    if (j['adjust'] is Map) {
      (j['adjust'] as Map).forEach((k, v) {
        if (v is num) s.adjust['$k'] = v.toInt();
      });
    }
    if (j['alert'] is Map) {
      (j['alert'] as Map).forEach((k, v) {
        if (v is bool) s.alert['$k'] = v;
      });
    }
    s.alertsOn = j['alertsOn'] as bool? ?? s.alertsOn;
    s.preMin = (j['preMin'] as num?)?.toInt() ?? 0;
    s.adhanSound = j['adhanSound'] as String? ?? s.adhanSound;
    s.reciter = j['reciter'] as String? ?? s.reciter;
    s.lat = (j['lat'] as num?)?.toDouble();
    s.lon = (j['lon'] as num?)?.toDouble();
    s.city = j['city'] as String? ?? '';
    return s;
  }
}

class Wird {
  int target;
  Map<String, int> days;

  Wird({this.target = 4, Map<String, int>? days}) : days = days ?? {};

  Map<String, dynamic> toJson() => {'target': target, 'days': days};

  static Wird fromJson(Map<String, dynamic> j) {
    final w = Wird(target: (j['target'] as num?)?.toInt() ?? 4);
    if (j['days'] is Map) {
      (j['days'] as Map).forEach((k, v) {
        if (v is num) w.days['$k'] = v.toInt();
      });
    }
    return w;
  }
}

String dayKey([DateTime? d]) {
  final x = d ?? DateTime.now();
  return '${x.year.toString().padLeft(4, '0')}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
}

class Store {
  static late SharedPreferences _p;
  static Settings settings = Settings();
  static Wird wird = Wird();
  static Map<String, bool> done = {};

  static Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    final raw = _p.getString('settings-v1');
    if (raw != null) {
      try {
        settings = Settings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    final wr = _p.getString('wird-v1');
    if (wr != null) {
      try {
        wird = Wird.fromJson(jsonDecode(wr) as Map<String, dynamic>);
      } catch (_) {}
    }
    final dn = _p.getString('prayer-done');
    if (dn != null) {
      try {
        (jsonDecode(dn) as Map).forEach((k, v) {
          if (v is bool) done['$k'] = v;
        });
      } catch (_) {}
    }
  }

  static Future<void> saveSettings() async => _p.setString('settings-v1', jsonEncode(settings.toJson()));

  static Future<void> saveWird() async => _p.setString('wird-v1', jsonEncode(wird.toJson()));

  static Future<void> saveDone() async => _p.setString('prayer-done', jsonEncode(done));

  static int streak() {
    final need = wird.target;
    bool ok(String d) => (wird.days[d] ?? 0) >= need && (wird.days[d] ?? 0) > 0;
    final now = DateTime.now();
    var cursor = now;
    if (!ok(dayKey(cursor))) cursor = cursor.subtract(const Duration(days: 1));
    var n = 0;
    while (ok(dayKey(cursor))) {
      n++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return n;
  }
}
