import 'dart:async';

/// سقف وقت لكل خطوة في بداية التطبيق. لو بلجن أو تخزين علّق، التطبيق بيفتح برضه
/// بدل ما يفضل شاشة فاضية ومحدش يعرف بيعمل إيه.
const bootLimit = Duration(milliseconds: 2500);

/// بتشغّل الخطوات مع بعض، كل واحدة بسقفها، وأي واحدة تفشل أو تتأخر مش بتوقف الباقي.
Future<void> bootSteps(
  List<Future<void> Function()> steps, {
  Duration limit = bootLimit,
}) async {
  await Future.wait(steps.map((step) async {
    try {
      await step().timeout(limit);
    } catch (_) {
      // الخطوة فشلت أو خدت وقتها: التطبيق بيفتح باللي معاه.
    }
  }));
}
