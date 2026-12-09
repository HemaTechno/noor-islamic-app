import 'dart:math' as math;

/// Compass maths, kept free of widgets so it can be read and tested on its own.
class V3 {
  final double x, y, z;
  const V3(this.x, this.y, this.z);
}

/// Exponential low-pass for a 3-vector.
V3 lowPass(V3? prev, V3 cur, double a) {
  if (prev == null) return cur;
  return V3(
    prev.x + a * (cur.x - prev.x),
    prev.y + a * (cur.y - prev.y),
    prev.z + a * (cur.z - prev.z),
  );
}

/// Tilt-compensated heading (degrees clockwise from magnetic north) of the phone's top edge, from the
/// accelerometer (gravity) and the magnetometer. Same maths as Android's getRotationMatrix.
/// Null when the readings are unusable (free fall, no field).
double? headingFrom(V3 a, V3 m) {
  final hx = m.y * a.z - m.z * a.y;
  final hy = m.z * a.x - m.x * a.z;
  final hz = m.x * a.y - m.y * a.x;
  final hn = math.sqrt(hx * hx + hy * hy + hz * hz);
  final an = math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z);
  if (hn < 1e-6 || an < 1e-6) return null;
  final ex = hx / hn, ey = hy / hn, ez = hz / hn;
  final ax = a.x / an, ay = a.y / an, az = a.z / an;
  final ny = az * ex - ax * ez;
  return (math.atan2(ey, ny) * 180 / math.pi + 360) % 360;
}

/// Signed shortest difference b - a, in (-180, 180].
double angDiff(double a, double b) {
  var d = ((b - a + 540) % 360) - 180;
  if (d == -180) d = 180;
  return d;
}

/// Circular smoothing: moves prev toward cur along the shortest arc. Small moves are damped hard
/// (steady needle), big moves follow quickly (no lag). Moves under [dead] degrees are ignored.
double smoothAngle(double? prev, double cur, {double dead = 0.25}) {
  if (prev == null) return ((cur % 360) + 360) % 360;
  final d = angDiff(prev, cur);
  final ad = d.abs();
  if (ad < dead) return prev;
  final k = ad > 15 ? 0.85 : ad > 5 ? 0.6 : ad > 1.5 ? 0.35 : 0.16;
  return (((prev + d * k) % 360) + 360) % 360;
}

/// Device angle to the qibla: positive = the qibla is clockwise (to the right) of where the phone points.
double qiblaDelta(double qibla, double heading) => angDiff(heading, qibla);

/// Great-circle distance to the Kaaba, in km.
int kmToKaaba(double lat, double lon) {
  const kLat = 21.4225, kLon = 39.8262;
  final r = math.pi / 180;
  final dl = (kLat - lat) * r;
  final dn = (kLon - lon) * r;
  final x = math.pow(math.sin(dl / 2), 2) +
      math.cos(lat * r) * math.cos(kLat * r) * math.pow(math.sin(dn / 2), 2);
  return (12742 * math.asin(math.sqrt(x))).round();
}
