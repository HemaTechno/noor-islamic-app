import 'package:http/http.dart' as http;

/// One GET with a little patience. A 429 is not a failure: the server says when to come back,
/// so we wait that long (Retry-After, in seconds) and try again instead of hammering it. A 5xx
/// gets a short backoff. Anything else is returned as it is.
Future<http.Response?> getWithRetry(
  Uri uri, {
  Map<String, String>? headers,
  Duration timeout = const Duration(seconds: 12),
  int tries = 3,
}) async {
  for (var i = 0; i < tries; i++) {
    try {
      final res = await http.get(uri, headers: headers).timeout(timeout);
      if (res.statusCode == 429) {
        final wait = int.tryParse(res.headers['retry-after'] ?? '') ?? (2 * (i + 1));
        if (i == tries - 1) return res;
        await Future.delayed(Duration(seconds: wait.clamp(1, 30)));
        continue;
      }
      if (res.statusCode >= 500 && i < tries - 1) {
        await Future.delayed(Duration(milliseconds: 400 * (i + 1)));
        continue;
      }
      return res;
    } catch (_) {
      if (i == tries - 1) return null;
      await Future.delayed(Duration(milliseconds: 400 * (i + 1)));
    }
  }
  return null;
}
