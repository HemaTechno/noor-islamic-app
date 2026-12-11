import 'package:flutter/services.dart';

/// Huawei and other aggressive ROMs stop background services unless the app is exempt from
/// battery optimisation. This asks the phone whether بصيرة is exempt, and opens the one system
/// screen that grants it. Never throws: in tests there is no channel and nothing to warn about.
const _power = MethodChannel('com.hematechno.baseera/power');

/// Set by the render tests so a screenshot can show the state a real phone would be in.
bool? powerTestOk;
bool? overlayTestOk;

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

/// «الظهور فوق التطبيقات»: أندرويد بيرفض يطلّع شاشة الأذان فوق تطبيق تاني من غيره،
/// وهواوي بتسميه بالاسم ده وبتخفي وراه شاشة كاملة.
Future<bool> overlayAllowed() async {
  final fake = overlayTestOk;
  if (fake != null) return fake;
  try {
    final v = await _power.invokeMethod<bool>('overlayStatus');
    return v ?? true;
  } catch (_) {
    return true;
  }
}

Future<bool> requestOverlay() async {
  try {
    final v = await _power.invokeMethod<bool>('overlayRequest');
    return v ?? false;
  } catch (_) {
    return false;
  }
}

/// شاشة إشعارات التطبيق نفسها في النظام (مش شاشة التطبيق العامة). على هواوي ممكن تكون
/// متسمّاة «الإشعارات» جوه صفحة التطبيق، فلو الشاشة دي مش موجودة بنرجع لصفحة التطبيق.
Future<bool> openNotifSettings() async {
  try {
    final v = await _power.invokeMethod<bool>('notifSettings');
    return v ?? false;
  } catch (_) {
    return false;
  }
}

/// صفحة التطبيق في إعدادات النظام: منها البطارية والظهور فوق التطبيقات والإشعارات.
Future<bool> openAppSettings() async {
  try {
    final v = await _power.invokeMethod<bool>('appSettings');
    return v ?? false;
  } catch (_) {
    return false;
  }
}
