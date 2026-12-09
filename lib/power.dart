import 'package:flutter/services.dart';

/// Huawei and other aggressive ROMs stop background services unless the app is exempt from
/// battery optimisation. This asks the phone whether بصيرة is exempt, and opens the one system
/// screen that grants it. Never throws: in tests there is no channel and nothing to warn about.
const _power = MethodChannel('com.hematechno.baseera/power');

/// Set by the render tests so a screenshot can show the state a real phone would be in.
bool? powerTestOk;

Future<bool> powerUnrestricted() async {
  final fake = powerTestOk;
  if (fake != null) return fake;
  try {
    final v = await _power.invokeMethod<bool>('status');
    return v ?? true;
  } catch (_) {
    return true;
  }
}

Future<bool> requestPowerExemption() async {
  try {
    final v = await _power.invokeMethod<bool>('request');
    return v ?? false;
  } catch (_) {
    return false;
  }
}
