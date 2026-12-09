import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:baseera/screens/settings_view.dart' show appVersion, appBuild;

/// The version the about screen prints must be the version we ship. It used to drift
/// silently (0.7.2/253 while the build was 0.7.4/255), so the two are tied together here.
void main() {
  test('the about screen matches pubspec', () {
    final pub = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*([0-9.]+)\+(\d+)\s*$', multiLine: true).firstMatch(pub);
    expect(m, isNotNull, reason: 'pubspec has no version: x.y.z+n line');
    expect(appVersion, m!.group(1));
    expect(appBuild, m.group(2));
  });
}
