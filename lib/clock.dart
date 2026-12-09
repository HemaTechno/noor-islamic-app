// One place that answers "what time is it now", so a test can hold it still.
// Nothing in the app sets [testNow]; only tests do, and only inside a test body.
DateTime? testNow;

DateTime clockNow() => testNow ?? DateTime.now();
