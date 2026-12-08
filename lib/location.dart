import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the app computes prayer times from. Cairo until a real fix arrives, exactly
/// like the old app's fallback.
class Loc {
  static double lat = 30.0444;
  static double lon = 31.2357;
  static String city = 'القاهرة';
  static bool fixed = false;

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
      if (c != null && c.isNotEmpty) city = c;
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
