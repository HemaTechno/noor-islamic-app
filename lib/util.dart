import 'package:flutter/material.dart';
import './clock.dart';

/// The six prayer keys, in the order the app shows them.
const prayerNames = <String, String>{
  'fajr': 'الفجر',
  'sunrise': 'الشروق',
  'dhuhr': 'الظهر',
  'asr': 'العصر',
  'maghrib': 'المغرب',
  'isha': 'العشاء',
};

/// Same labels, same order as `METHODS` in the old app (src/prayer.ts).
const methods = <MapEntry<String, String>>[
  MapEntry('Egyptian', 'الهيئة المصرية العامة للمساحة'),
  MapEntry('MuslimWorldLeague', 'رابطة العالم الإسلامي'),
  MapEntry('UmmAlQura', 'أم القرى (مكة)'),
  MapEntry('Karachi', 'جامعة العلوم الإسلامية كراتشي'),
  MapEntry('Dubai', 'دبي'),
  MapEntry('Qatar', 'قطر'),
  MapEntry('Kuwait', 'الكويت'),
  MapEntry('NorthAmerica', 'أمريكا الشمالية (ISNA)'),
  MapEntry('Turkey', 'تركيا (ديانت)'),
  MapEntry('Singapore', 'سنغافورة'),
  MapEntry('MoonsightingCommittee', 'لجنة رؤية الهلال'),
];

const _arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

/// Latin digits to Arabic-Indic, the way every number in the app is written.
String ar(Object? v) {
  final s = '$v';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = '0123456789'.indexOf(ch);
    b.write(i >= 0 ? _arabicDigits[i] : ch);
  }
  return b.toString();
}

String pad2(int n) => n.toString().padLeft(2, '0');

/// A surah name as it should read in a list or a header: the mushaf text carries the harakat
/// and the alef wasla, and a UI face either loses them or shapes ٱ as a separate alef, so the
/// names are shown plain and every font renders them the same way.
String plainName(String s) {
  const wasla = '\u0671';
  final noHarakat = s.replaceAll(RegExp('[\u064B-\u0652\u0670\u06D6-\u06ED\u0640]'), '');
  return noHarakat.replaceAll(wasla, 'ا').replaceAll('\u0622', 'ا').trim();
}

/// The ayah count in the form Arabic actually uses: ١ آية, ٢ آيتان, ٣-١٠ آيات, ١١+ آية.
String ayahCount(int n) {
  if (n == 1) return 'آية واحدة';
  if (n == 2) return 'آيتان';
  if (n >= 3 && n <= 10) return '${ar('$n')} آيات';
  return '${ar('$n')} آية';
}

/// U+FDFA (the ﷺ ligature) is not in the shipped fonts, so it drew as a box.
/// The hadith text spells it out instead.
String salawat(String s) => s.replaceAll('\ufdfa', 'صلى\u00a0الله\u00a0عليه\u00a0وسلم');

/// ٩:٠٥ م
String fmtHM(int h, int m) {
  final ap = h >= 12 ? 'م' : 'ص';
  final hh = h % 12 == 0 ? 12 : h % 12;
  return '${ar(hh)}:${ar(pad2(m))} $ap';
}

/// yyyy-m-d, the key the app has always used for a day.
String dayKey([DateTime? d]) {
  final x = d ?? clockNow();
  return '${x.year}-${x.month}-${x.day}';
}

/// A tiny broadcast bus: one screen changes a setting and the shell rebuilds.
class Bus {
  static final List<void Function()> _ls = [];
  static void add(void Function() l) => _ls.add(l);
  static void remove(void Function() l) => _ls.remove(l);
  static void fire() {
    for (final l in List.of(_ls)) {
      l();
    }
  }
}

/// Screen padding under a floating top bar.
double topPad(BuildContext context) => MediaQuery.of(context).padding.top + 16;
