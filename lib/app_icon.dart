import 'package:flutter/services.dart';
import 'package:hijri/hijri_calendar.dart';

import 'settings.dart';
import './clock.dart';

/// One launcher icon shipped in the APK (an activity-alias each, see AndroidManifest).
class AppIconVariant {
  final String id;
  final String label;
  const AppIconVariant(this.id, this.label);
}

const appIconVariants = <AppIconVariant>[
  AppIconVariant('default', 'الافتراضي'),
  AppIconVariant('ramadan', 'رمضان'),
  AppIconVariant('fitr', 'عيد الفطر'),
  AppIconVariant('adha', 'عيد الأضحى'),
];

/// The occasion icon for a day, by the Hijri calendar: Ramadan for the whole month, the first
/// three days of Shawwal for Eid al-Fitr, and 10-13 Dhu al-Hijjah for Eid al-Adha.
String autoIconId(DateTime now) {
  final h = HijriCalendar.fromDate(now);
  if (h.hMonth == 9) return 'ramadan';
  if (h.hMonth == 10 && h.hDay <= 3) return 'fitr';
  if (h.hMonth == 12 && h.hDay >= 10 && h.hDay <= 13) return 'adha';
  return 'default';
}

/// What the settings and today's date ask for: the manual pick, or the calendar's own.
String wantedIcon(Settings s, DateTime now) =>
    s.iconMode == 'auto' ? autoIconId(now) : s.iconMode;

class AppIcons {
  static const _ch = MethodChannel('com.hematechno.baseera/icon');

  static Future<String?> current() async {
    try {
      return await _ch.invokeMethod<String>('get');
    } catch (_) {
      return null;
    }
  }

  static Future<bool> apply(String id) async {
    try {
      return await _ch.invokeMethod<bool>('set', {'id': id}) ?? false;
    } catch (_) {
      return false;
    }
  }
}

/// Switches the launcher icon to what the settings and today's Hijri date ask for.
/// Cheap to call on every launch: it does nothing when the icon is already right.
Future<bool> syncAppIcon({DateTime? now}) async {
  final want = wantedIcon(SettingsStore.current, now ?? clockNow());
  final have = await AppIcons.current();
  if (have == want) return false;
  return AppIcons.apply(want);
}
