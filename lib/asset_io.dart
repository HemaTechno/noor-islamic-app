import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// How the app reads a bundled asset. Production uses the asset bundle; the render tests swap in a
/// plain file read, because rootBundle never resolves inside the test harness for the big data files.
typedef AssetLoader = Future<String> Function(String path);

AssetLoader assetLoader = rootBundle.loadString;

/// True inside the widget tests, where an isolate future would deadlock the fake clock.
/// Set by the test harness through [assetLoader] being swapped, or by the environment.
bool inTestHarness() {
  try {
    return const bool.fromEnvironment('FLUTTER_TEST') ||
        (Platform.environment['FLUTTER_TEST'] ?? '').isNotEmpty;
  } catch (_) {
    return false;
  }
}
