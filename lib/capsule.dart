import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// الجزيرة: كبسولة بنرسمها إحنا فوق الشاشة على أي أندرويد، فيها الصلاة الجاية والوقت
/// الفاضل عليها بأرقام عربية. مش إشعار، ومش حاجة خاصة بهواوي — نافذة فوق التطبيقات
/// بصلاحية «الظهور فوق التطبيقات» اللي بنطلبها أصلًا.
const _capsule = MethodChannel('com.hematechno.baseera/capsule');

/// ألوان الكبسولة — نفس الترتيب والقيم في IslandCapsule.kt.
const capsuleTints = <Color>[
  Color(0xFFD9B36A), // ذهبي
  Color(0xFF8FE0AE), // أخضر
  Color(0xFF8FC2FF), // أزرق
  Color(0xFFC2A8FF), // بنفسجي
  Color(0xFFF2F2F2), // أبيض
];

Future<void> capsuleStart({int tint = 0}) async {
  try {
    await _capsule.invokeMethod('start', {'tint': tint});
  } catch (_) {}
}

/// تغيير لون الكبسولة وهي شغالة.
Future<void> capsuleSetTint(int tint) async {
  try {
    await _capsule.invokeMethod('tint', {'tint': tint});
  } catch (_) {}
}

Future<void> capsuleStop() async {
  try {
    await _capsule.invokeMethod('stop');
  } catch (_) {}
}

/// بتتنادى كل ما الودجت يتحدّث أو التطبيق يفتح، عشان الكبسولة تفضل متطابقة مع الوقت.
Future<void> capsuleRefresh() async {
  try {
    await _capsule.invokeMethod('refresh');
  } catch (_) {}
}
