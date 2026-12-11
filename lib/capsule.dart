import 'package:flutter/services.dart';

/// الجزيرة: كبسولة بنرسمها إحنا فوق الشاشة على أي أندرويد، فيها الصلاة الجاية والوقت
/// الفاضل عليها بأرقام عربية. مش إشعار، ومش حاجة خاصة بهواوي — نافذة فوق التطبيقات
/// بصلاحية «الظهور فوق التطبيقات» اللي بنطلبها أصلًا.
const _capsule = MethodChannel('com.hematechno.baseera/capsule');

Future<void> capsuleStart() async {
  try {
    await _capsule.invokeMethod('start');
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
