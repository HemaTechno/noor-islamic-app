import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'util.dart';

/// Where the app computes prayer times from. Cairo until a real fix arrives, exactly
/// like the old app's fallback.
class Loc {
  static double lat = 30.0444;
  static double lon = 31.2357;
  static String city = 'القاهرة';

  /// True once the user has named the city themselves, so [label] can tell a typed
  /// name from the Cairo fallback the old app shipped with.
  static bool named = false;
  static bool fixed = false;

  /// What the prayer card calls this place: the name the user typed, else «موقعك الحالي»
  /// once there is a real fix, else the Cairo fallback. No network lookup: a name we do
  /// not have stays unnamed, and the app works with no connection at all.
  static String get label => named && city.isNotEmpty ? city : (fixed ? 'موقعك الحالي' : 'القاهرة');

  /// Saves a name the user typed. An empty name goes back to «موقعك الحالي».
  static Future<void> setName(String name) async {
    final n = name.trim();
    city = n.isEmpty ? 'القاهرة' : n;
    named = n.isNotEmpty;
    try {
      final sp = await SharedPreferences.getInstance();
      if (n.isEmpty) {
        await sp.remove('loc-city');
      } else {
        await sp.setString('loc-city', n);
      }
    } catch (_) {}
    Bus.fire();
  }

  /// Takes a town from the built-in list: the name the user picked, and its own coordinates.
  /// Marked as fixed, so the label shows the town and the times stop leaning on the fallback.
  static Future<void> setMarkaz(String name, double lat0, double lon0) async {
    lat = lat0;
    lon = lon0;
    city = name;
    named = true;
    fixed = true;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setDouble('loc-lat', lat);
      await sp.setDouble('loc-lon', lon);
      await sp.setString('loc-city', name);
    } catch (_) {}
    Bus.fire();
  }

  static Future<void> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final a = sp.getDouble('loc-lat');
      final b = sp.getDouble('loc-lon');
      final c = sp.getString('loc-city');
      if (a != null && b != null) {
        lat = a;
        lon = b;
        fixed = true;
      }
      if (c != null && c.isNotEmpty) {
        city = c;
        named = true;
      }
    } catch (_) {}
  }

  /// Asks for permission and takes one fix. Returns true when the position moved.
  static Future<bool> refresh() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return false;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 12)),
      );
      lat = pos.latitude;
      lon = pos.longitude;
      fixed = true;
      final sp = await SharedPreferences.getInstance();
      await sp.setDouble('loc-lat', lat);
      await sp.setDouble('loc-lon', lon);
      return true;
    } catch (_) {
      return false;
    }
  }
}
