import 'quran_audio.dart';
import 'quran_full.dart';

/// ما يفهمه المايك في المصحف: «سورة كذا»، «سورة كذا آية كذا»، «صفحة كذا»، «الجزء كذا».
///
/// الكلام اللي راجع من محرّك الصوت على الجهاز مش مضمون: بيرجّع أرقام مرة وكلام مرة،
/// وبيكتب الاسم بهمزات وألفات مختلفة، وبيسيب «ال» في الأول أو بيشيلها. عشان كده كل
/// اللي بيوصل بيتطبّع الأول (تشكيل، همزات، تاء مربوطة، ألف مقصورة، أرقام عربية) وبعدين
/// يتطابق مع أسماء السور المحفوظة في التطبيق، من غير أي نت.
class VoiceTarget {
  /// الصفحة اللي المفروض المصحف يروح لها.
  final int page;

  /// اللي بيتقال للقارئ بعد ما يروح، زي «سورة الكهف — صفحة ٢٩٣».
  final String label;

  const VoiceTarget(this.page, this.label);
}

/// تطبيع النص العربي للمقارنة: نشيل التشكيل والتطويل، نوحّد الهمزات والألف المقصورة
/// والتاء المربوطة، نحوّل الأرقام الهندية لأرقام عادية، ونلمّ المسافات.
String normAr(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    // تشكيل وتطويل وعلامات الوقف
    if ((r >= 0x064B && r <= 0x0652) ||
        r == 0x0670 ||
        r == 0x0640 ||
        (r >= 0x06D6 && r <= 0x06ED) ||
        (r >= 0x0610 && r <= 0x061A) ||
        r == 0x0653 ||
        r == 0x0654 ||
        r == 0x0655) {
      continue;
    }
    var c = r;
    if (c == 0x0671) c = 0x0627; // ٱ → ا
    if (c == 0x0623 || c == 0x0625 || c == 0x0622) c = 0x0627; // أ إ آ → ا
    if (c == 0x0649) c = 0x064A; // ى → ي
    if (c == 0x0629) c = 0x0647; // ة → ه
    if (c == 0x0624) c = 0x0648; // ؤ → و
    if (c == 0x0626) c = 0x064A; // ئ → ي
    if (c == 0x06A9) c = 0x0643; // ک → ك
    if (c == 0x06CC) c = 0x064A; // ی → ي
    if (c >= 0x0660 && c <= 0x0669) c = 0x0030 + (c - 0x0660); // ٠-٩
    if (c >= 0x06F0 && c <= 0x06F9) c = 0x0030 + (c - 0x06F0); // ۰-۹
    b.writeCharCode(c);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

List<String> _words(String s) =>
    normAr(s).split(' ').where((w) => w.isNotEmpty).toList();

const _units = <String, int>{
  'واحد': 1,
  'احدي': 1,
  'احد': 1,
  'اثنان': 2,
  'اثنين': 2,
  'اثنتين': 2,
  'ثلاثه': 3,
  'ثلاث': 3,
  'تلاته': 3,
  'تلات': 3,
  'تمانيه': 8,
  'اربعه': 4,
  'اربع': 4,
  'خمسه': 5,
  'خمس': 5,
  'سته': 6,
  'ست': 6,
  'سبعه': 7,
  'سبع': 7,
  'ثمانيه': 8,
  'ثمان': 8,
  'تسعه': 9,
  'تسع': 9,
};

const _tens = <String, int>{
  'عشرون': 20,
  'عشرين': 20,
  'ثلاثون': 30,
  'ثلاثين': 30,
  'اربعون': 40,
  'اربعين': 40,
  'خمسون': 50,
  'خمسين': 50,
  'ستون': 60,
  'ستين': 60,
  'سبعون': 70,
  'سبعين': 70,
  'ثمانون': 80,
  'ثمانين': 80,
  'تسعون': 90,
  'تسعين': 90,
};

const _hundreds = <String, int>{
  'مئه': 100,
  'ماءه': 100,
  'ميه': 100,
  'مائه': 100,
  'مئتين': 200,
  'ماءتين': 200,
  'ميتين': 200,
};

/// أرقام الترتيب زي «الجزء العاشر» و«الحادي والعشرين».
const _ordinals = <String, int>{
  'اول': 1,
  'اولي': 1,
  'ثاني': 2,
  'ثانيه': 2,
  'ثالث': 3,
  'ثالثه': 3,
  'رابع': 4,
  'رابعه': 4,
  'خامس': 5,
  'خامسه': 5,
  'سادس': 6,
  'سادسه': 6,
  'سابع': 7,
  'سابعه': 7,
  'ثامن': 8,
  'ثامنه': 8,
  'تاسع': 9,
  'تاسعه': 9,
  'عاشر': 10,
  'عاشره': 10,
};

/// أسماء السور اللي الناس بتقولها غير المكتوب في المصحف.
const _aliases = <String, int>{
  'ياسين': 36,
  'يس': 36,
  'طه': 20,
  'طاها': 20,
  'ص': 38,
  'ق': 50,
  'ن': 68,
  'ال عمران': 3,
  'الرحمن': 55,
  'الملك': 67,
  'الكهف': 18,
  'المسد': 111,
  'الاخلاص': 112,
};

/// الرقم من كلام عادي: «تلات مية وتسعة وتسعين»، «مئتين وسته»، أو أرقام مكتوبة.
int? arNumber(String said) {
  final toks = _words(said).map((w) => w.startsWith('و') && w.length > 2 ? w.substring(1) : w).toList();
  var total = 0;
  var any = false;
  for (var i = 0; i < toks.length; i++) {
    var w = toks[i];
    if (w.startsWith('ال') && w.length > 3) w = w.substring(2);
    final digits = int.tryParse(w);
    if (digits != null) {
      total += digits;
      any = true;
      continue;
    }
    final ord = _ordinals[w];
    if (ord != null) {
      total += ord;
      any = true;
      continue;
    }
    final unit = _units[w];
    if (unit != null) {
      final next = i + 1 < toks.length ? toks[i + 1] : '';
      if (next == 'عشر' || next == 'عشره') {
        total += 10 + unit;
        i++;
      } else if (_hundreds[next] == 100) {
        total += unit * 100;
        i++;
      } else {
        total += unit;
      }
      any = true;
      continue;
    }
    if (w == 'عشره') {
      total += 10;
      any = true;
      continue;
    }
    if (w == 'حادي' || w == 'حاديه') {
      // «الحادي عشر» = ١١، و«الحادي والعشرين» = ٢١ (العشرين بتتحسب لوحدها).
      final next = i + 1 < toks.length ? toks[i + 1] : '';
      if (next == 'عشر' || next == 'عشره') {
        total += 11;
        i++;
      } else {
        total += 1;
      }
      any = true;
      continue;
    }
    final ten = _tens[w];
    if (ten != null) {
      total += ten;
      any = true;
      continue;
    }
    final hundred = _hundreds[w];
    if (hundred != null) {
      total += hundred;
      any = true;
      continue;
    }
  }
  return any ? total : null;
}

/// اسم السورة كما ينطقه الناس: من غير «سُورَةُ» ومن غير تشكيل.
String _plain(String name) => normAr(name.replaceFirst('سُورَةُ ', ''));

/// السورة اللي في الكلام: بنجرّب أسماء السور كلها وناخد أطول اسم اتطابق، وبنسامح
/// حرف واحد في الأسماء الطويلة لأن محرّك الصوت بيغلط في الحروف المتشابهة.
Surah? matchSurah(String said) {
  final w = _words(said);
  if (w.isEmpty) return null;
  final joined = w.join(' ');
  for (final a in _aliases.entries) {
    final idx = joined.indexOf(a.key);
    final whole = idx >= 0 &&
        (idx == 0 || joined[idx - 1] == ' ') &&
        (idx + a.key.length == joined.length || joined[idx + a.key.length] == ' ');
    if (whole) return Quran.surahs[a.value - 1];
  }
  Surah? best;
  var bestLen = 0;
  for (final s in Quran.surahs) {
    for (final cand in {_plain(s.name), _plain(s.shortName)}) {
      if (cand.isEmpty) continue;
      final idx = joined.indexOf(cand);
      final whole = idx >= 0 &&
          (idx == 0 || joined[idx - 1] == ' ') &&
          (idx + cand.length == joined.length || joined[idx + cand.length] == ' ');
      if (whole && cand.length > bestLen) {
        best = s;
        bestLen = cand.length;
      }
    }
  }
  if (best != null) return best;
  // ولا اسم اتطابق حرفيًا: نسامح حرف واحد في الأسماء من خمسة حروف وطالع.
  // ولا اسم اتطابق حرفيًا: نسامح حرف واحد في الأسماء الطويلة بس (٦ حروف وطالع)، ولو
  // أكتر من سورة اتطابقت بنفس المسافة يبقى الكلام مش واضح وما نروحش لمكان غلط.
  final n = w.length;
  var ties = 0;
  for (final s in Quran.surahs) {
    for (final cand in {_plain(s.name), _plain(s.shortName)}) {
      if (cand.length < 6) continue;
      final cl = cand.split(' ').length;
      if (cl > n) continue;
      for (var i = 0; i + cl <= n; i++) {
        final win = w.sublist(i, i + cl).join(' ');
        if ((win.length - cand.length).abs() > 1) continue;
        if (_lev(win, cand) <= 1) {
          if (cand.length > bestLen) {
            best = s;
            bestLen = cand.length;
            ties = 1;
          } else if (cand.length == bestLen) {
            ties++;
          }
        }
      }
    }
  }
  return ties > 1 ? null : best;
}

int _lev(String a, String b) {
  final m = a.length, n = b.length;
  var prev = List<int>.generate(n + 1, (i) => i);
  var cur = List<int>.filled(n + 1, 0);
  for (var i = 1; i <= m; i++) {
    cur[0] = i;
    for (var j = 1; j <= n; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var v = prev[j] + 1;
      if (cur[j - 1] + 1 < v) v = cur[j - 1] + 1;
      if (prev[j - 1] + cost < v) v = prev[j - 1] + cost;
      cur[j] = v;
    }
    final t = prev;
    prev = cur;
    cur = t;
  }
  return prev[n];
}

/// أول صفحة في كل جزء، محسوبة من بيانات الآيات نفسها (مش قائمة مكتوبة بالإيد).
Map<int, int> juzFirstPage() {
  final out = <int, int>{};
  for (final s in Quran.surahs) {
    for (var a = 0; a < s.ayahs.length; a++) {
      if (a >= s.juz.length || a >= s.pages.length) continue;
      final j = s.juz[a];
      final p = s.pages[a];
      if (j <= 0 || p <= 0) continue;
      final cur = out[j];
      if (cur == null || p < cur) out[j] = p;
    }
  }
  return out;
}

String arDigits(int n) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  final s = n.toString();
  final b = StringBuffer();
  for (final c in s.codeUnits) {
    b.write(c >= 0x30 && c <= 0x39 ? d[c - 0x30] : String.fromCharCode(c));
  }
  return b.toString();
}

/// اللي الكلام معناه، ولا null لو مفهمناهوش.
VoiceTarget? parseVoiceCommand(String said, {Map<int, int>? juzPages}) {
  final w = _words(said);
  if (w.isEmpty) return null;
  final joined = w.join(' ');
  final has = (List<String> keys) => keys.any((k) => w.contains(k));

  final surah = matchSurah(said);

  // «سورة الكهف آية ٥» — الآية بتروح لصفحتها.
  if (surah != null && has(['ايه', 'اية', 'الايه', 'الايه'])) {
    final at = w.indexWhere((x) => x == 'ايه' || x == 'اية');
    final after = at >= 0 && at + 1 < w.length ? w.sublist(at + 1).join(' ') : '';
    final n = arNumber(after) ?? arNumber(joined);
    if (n != null && n >= 1 && n <= surah.ayahs.length) {
      final p = n - 1 < surah.pages.length ? surah.pages[n - 1] : 0;
      if (p > 0) {
        return VoiceTarget(
            p, 'سورة ${_plain(surah.shortName)} — آية ${arDigits(n)} — صفحة ${arDigits(p)}');
      }
    }
    return VoiceTarget(Quran.firstPage[surah.n] ?? 1, 'سورة ${_plain(surah.shortName)}');
  }

  // «صفحة ٢٩٣»
  if (has(['صفحه', 'الصفحه', 'صفحات'])) {
    final n = arNumber(joined);
    if (n != null && n >= 1 && n <= mushafPages) {
      return VoiceTarget(n, 'صفحة ${arDigits(n)}');
    }
  }

  // «الجزء العاشر»
  if (has(['جزء', 'الجزء', 'اجزاء'])) {
    final n = arNumber(joined);
    final pages = juzPages ?? juzFirstPage();
    if (n != null && pages.containsKey(n)) {
      final p = pages[n]!;
      return VoiceTarget(p, 'الجزء ${arDigits(n)} — صفحة ${arDigits(p)}');
    }
  }

  if (surah != null) {
    final p = Quran.firstPage[surah.n] ?? 1;
    return VoiceTarget(p, 'سورة ${_plain(surah.shortName)} — صفحة ${arDigits(p)}');
  }

  // رقم لوحده = صفحة.
  final n = arNumber(joined);
  if (n != null && n >= 1 && n <= mushafPages && w.length == 1) {
    return VoiceTarget(n, 'صفحة ${arDigits(n)}');
  }
  return null;
}


/// اللي المايك بيطلبه في التلاوة: سورة (وربما قارئ معيّن).
class PlayTarget {
  final int surah;
  final String? reciterId;
  final String label;
  const PlayTarget(this.surah, this.reciterId, this.label);
}

String _stripAl(String w) => w.startsWith('ال') && w.length > 3 ? w.substring(2) : w;

/// أسماء مش بتفرّق قارئ عن قارئ.
const _reciterNoise = {'محمد', 'احمد', 'علي', 'عبد', 'رحمن', 'بن', 'ابن', 'صمد'};

/// القارئ اللي اتسمّى: بنقارن كلمات اسمه (من غير «محمد» و«عبد» و«ال») بكلامه.
Reciter? matchReciter(String said) {
  final w = _words(said)
      .map(_stripAl)
      .map((x) => x.startsWith('لل') && x.length > 4 ? x.substring(2) : x)
      .map((x) => x.startsWith('ل') && x.length > 4 ? x.substring(1) : x)
      .toList();
  Reciter? best;
  var bestLen = 0;
  for (final r in reciters) {
    final rw = _words(r.name).map(_stripAl).where((x) => x.length >= 4).toList();
    for (final cand in rw) {
      if (_reciterNoise.contains(cand)) continue;
      for (final u in w) {
        final hit = u == cand ||
            (cand.length >= 5 && u.length >= 5 && (u.contains(cand) || cand.contains(u))) ||
            (cand.length >= 5 && (u.length - cand.length).abs() <= 1 && _lev(u, cand) <= 1);
        if (hit && cand.length > bestLen) {
          best = r;
          bestLen = cand.length;
        }
      }
    }
  }
  return best;
}

/// «شغّل سورة الكهف» و«الكهف للعجمي» في التلاوة.
PlayTarget? parsePlayCommand(String said) {
  final s = normAr(said);
  if (s.isEmpty) return null;
  final surah = matchSurah(said);
  if (surah == null) return null;
  final r = matchReciter(said);
  final label = r == null
      ? 'سورة ${_plain(surah.shortName)}'
      : 'سورة ${_plain(surah.shortName)} — ${r.name}';
  return PlayTarget(surah.n, r?.id, label);
}
