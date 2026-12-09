import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'markaz.dart';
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

  /// True when the name came from the user (typed or picked), not from the phone's own fix.
  /// A name the user chose is never overwritten by a later fix; a name the fix gave us is.
  static bool manual = false;

  /// The nearest town in the built-in list to a point, with its distance in kilometres, or
  /// null when nothing is close enough to claim. Pure maths, so it can be tested.
  static ({Markaz town, double km})? nearestTown(double la, double lo, {double withinKm = 40}) {
    ({Markaz town, double km})? best;
    for (final m in markaz) {
      final km = distanceKm(la, lo, m.lat, m.lon);
      if (best == null || km < best.km) best = (town: m, km: km);
    }
    if (best == null || best.km > withinKm) return null;
    return best;
  }

  /// Great-circle distance in kilometres.
  static double distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  /// What the prayer card calls this place: the name the user typed, else «موقعك الحالي»
  /// once there is a real fix, else the Cairo fallback. No network lookup: a name we do
  /// not have stays unnamed, and the app works with no connection at all.
  static String get label => named && city.isNotEmpty ? city : (fixed ? 'موقعك الحالي' : 'القاهرة');

  /// Saves a name the user typed. An empty name goes back to «موقعك الحالي».
  static Future<void> setName(String name) async {
    final n = name.trim();
    city = n.isEmpty ? 'القاهرة' : n;
    named = n.isNotEmpty;
    manual = n.isNotEmpty;
    try {
      final sp = await SharedPreferences.getInstance();
      if (n.isEmpty) {
        await sp.remove('loc-city');
      } else {
        await sp.setString('loc-city', n);
      }
      await sp.setBool('loc-manual', manual);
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
    manual = true;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setDouble('loc-lat', lat);
      await sp.setDouble('loc-lon', lon);
      await sp.setString('loc-city', name);
      await sp.setBool('loc-manual', true);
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
      manual = sp.getBool('loc-manual') ?? false;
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
      // The town names itself from the fix, so he never has to pick a governorate and a town
      // by hand. A name he chose himself is left alone; the list stays there as the fallback.
      if (!manual) {
        final near = nearestTown(lat, lon);
        if (near != null && near.town.name != city) {
          city = near.town.name;
          named = true;
          await sp.setString('loc-city', city);
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
