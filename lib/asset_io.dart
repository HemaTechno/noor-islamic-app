import 'package:flutter/services.dart';

/// How the app reads a bundled asset. Production uses the asset bundle; the render tests swap in a
/// plain file read, because rootBundle never resolves inside the test harness for the big data files.
typedef AssetLoader = Future<String> Function(String path);

AssetLoader assetLoader = rootBundle.loadString;
