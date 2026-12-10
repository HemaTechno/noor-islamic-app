import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:baseera/asset_io.dart';
import 'package:baseera/quran_full.dart';
import 'package:baseera/voice_nav.dart';

void main() {
  setUpAll(() async {
    assetLoader = (p) async => File(p).readAsStringSync();
    await Quran.load();
  });

  test('الأرقام من الكلام ومن الأرقام', () {
    expect(arNumber('٢٩٣'), 293);
    expect(arNumber('293'), 293);
    expect(arNumber('صفحة مئتين وسته'), 206);
    expect(arNumber('تلات مية وتسعه وتسعين'), 399);
    expect(arNumber('عشره'), 10);
    expect(arNumber('الحادي عشر'), 11);
    expect(arNumber('الحادي والعشرين'), 21);
    expect(arNumber('خمسه'), 5);
    expect(arNumber('ولا حاجه'), null);
  });

  test('التطبيع بيوحّد الهمزات والتشكيل', () {
    expect(normAr('سُورَةُ الكَهْفِ'), 'سوره الكهف');
    expect(normAr('أحمد'), 'احمد');
    expect(normAr('إسراء'), 'اسراء');
    expect(normAr('٢٩٣'), '293');
  });

  test('اسم السورة بيتطابق مع تشكيل ومن غير «سورة»', () {
    expect(matchSurah('سورة الكهف')?.n, 18);
    expect(matchSurah('الكهف')?.n, 18);
    expect(matchSurah('سُورَةُ يس')?.n, 36);
    expect(matchSurah('سوره ياسين')?.n, 36);
    expect(matchSurah('ال عمران')?.n, 3);
    expect(matchSurah('كلام فاضي'), null);
  });

  test('«سورة الكهف» تروح لأول صفحة فيها', () {
    final t = parseVoiceCommand('سورة الكهف');
    expect(t, isNotNull);
    expect(t!.page, Quran.firstPage[18]);
    expect(t.label, contains('الكهف'));
  });

  test('«صفحة ٢٩٣» تروح للصفحة نفسها', () {
    expect(parseVoiceCommand('صفحة مئتين وثلاثة وتسعين')?.page, 293);
    expect(parseVoiceCommand('الصفحه ٢٩٣')?.page, 293);
  });

  test('«سورة الكهف آية ٥» تروح لصفحة الآية', () {
    final s = Quran.surahs[17];
    final t = parseVoiceCommand('سورة الكهف آية ٥');
    expect(t, isNotNull);
    expect(t!.page, s.pages[4]);
  });

  test('«الجزء العاشر» يروح لأول صفحة في الجزء', () {
    final pages = juzFirstPage();
    expect(pages[10], isNotNull);
    final t = parseVoiceCommand('الجزء العاشر');
    expect(t, isNotNull);
    expect(t!.page, pages[10]);
  });

  test('كل الأجزاء الـ٣٠ ليها صفحة', () {
    final pages = juzFirstPage();
    for (var j = 1; j <= 30; j++) {
      expect(pages[j], isNotNull, reason: 'الجزء $j');
      expect(pages[j]! >= 1 && pages[j]! <= mushafPages, isTrue);
    }
  });

  test('«شغّل سورة الكهف» في التلاوة', () {
    final t = parsePlayCommand('شغّل سورة الكهف');
    expect(t, isNotNull);
    expect(t!.surah, 18);
    expect(t.reciterId, null);
  });

  test('القارئ بيتعرف من كلامه', () {
    expect(matchReciter('سورة الكهف للعجمي')?.id, 'ar.ahmedalajmi');
    expect(matchReciter('سورة يس للحصري')?.id, 'mq.husary');
    expect(matchReciter('سورة الملك للسديس')?.id, 'mq.sudais');
    expect(matchReciter('سورة الرحمن')?.id, null);
    final t = parsePlayCommand('شغّل سورة يس للشريم');
    expect(t!.surah, 36);
    expect(t.reciterId, 'mq.shuraim');
    expect(t.label, contains('الشريم'));
  });

  test('الكلام اللي مفيهوش حاجة مفهومة بيرجع null', () {
    expect(parseVoiceCommand('افتح اليوتيوب'), null);
    expect(parseVoiceCommand(''), null);
  });
}
