// Compass maths, kept free of React so it can be unit-tested with plain node.

export type V3 = { x: number; y: number; z: number };

/** Exponential low-pass for a 3-vector. */
export function lowPass(prev: V3 | null, cur: V3, a: number): V3 {
  if (!prev) return { ...cur };
  return { x: prev.x + a * (cur.x - prev.x), y: prev.y + a * (cur.y - prev.y), z: prev.z + a * (cur.z - prev.z) };
}

/**
 * Tilt-compensated heading (degrees clockwise from magnetic north) of the phone's top edge,
 * from the accelerometer (gravity) and magnetometer. Same maths as Android's getRotationMatrix.
 * Returns null when the readings are unusable (free fall, no field).
 */
export function headingFrom(a: V3, m: V3): number | null {
  // H = M x A is "east" in device coordinates, N = A x H is "north" (horizontal).
  const hx = m.y * a.z - m.z * a.y;
  const hy = m.z * a.x - m.x * a.z;
  const hz = m.x * a.y - m.y * a.x;
  const hn = Math.hypot(hx, hy, hz);
  const an = Math.hypot(a.x, a.y, a.z);
  if (hn < 1e-6 || an < 1e-6) return null;
  const ex = hx / hn, ey = hy / hn, ez = hz / hn;
  const ax = a.x / an, ay = a.y / an, az = a.z / an;
  const ny = az * ex - ax * ez;
  return ((Math.atan2(ey, ny) * 180) / Math.PI + 360) % 360;
}

/** Signed shortest difference b - a in (-180, 180]. */
export function angDiff(a: number, b: number): number {
  let d = ((b - a + 540) % 360) - 180;
  if (d === -180) d = 180;
  return d;
}

/**
 * Circular smoothing: moves `prev` toward `cur` along the shortest arc (never the long way round the 359/0 wrap).
 * Small moves are damped hard (steady needle), big moves follow quickly (no lag). Moves under `dead` degrees are ignored.
 */
export function smoothAngle(prev: number | null, cur: number, dead = 0.25): number {
  if (prev === null) return ((cur % 360) + 360) % 360;
  const d = angDiff(prev, cur);
  const ad = Math.abs(d);
  if (ad < dead) return prev;
  const k = ad > 15 ? 0.85 : ad > 5 ? 0.6 : ad > 1.5 ? 0.35 : 0.16;
  return (((prev + d * k) % 360) + 360) % 360;
}

/** Device angle to qibla: positive = qibla is clockwise (to the right) of where the phone points. */
export function qiblaDelta(qibla: number, heading: number): number {
  return angDiff(heading, qibla);
}

/** SVG path for the wedge from the 0 line to `deg` (signed, -180..180) around centre (c,c) with radius r. */
export function wedgePath(c: number, r: number, deg: number): string {
  if (Math.abs(deg) < 0.5) return '';
  const rad = (d: number) => ((d - 90) * Math.PI) / 180;
  const p = (d: number) => `${(c + r * Math.cos(rad(d))).toFixed(2)} ${(c + r * Math.sin(rad(d))).toFixed(2)}`;
  const large = Math.abs(deg) > 180 ? 1 : 0;
  const sweep = deg > 0 ? 1 : 0;
  return `M ${c} ${c} L ${p(0)} A ${r} ${r} 0 ${large} ${sweep} ${p(deg)} Z`;
}
