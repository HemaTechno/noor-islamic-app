/// Egyptian governorates and markaz, so the times follow the town the user actually lives in
/// even when the GPS is off or the phone only knows the governorate.
///
/// Coordinates come from a geocode of each town's own name, not from the governorate capital:
/// prayer times move a minute or two per 10-15 km, so a markaz that is 40 km from the capital
/// needs its own point.
class Markaz {
  final String gov;
  final String name;
  final double lat;
  final double lon;
  const Markaz(this.gov, this.name, this.lat, this.lon);
}

const markaz = <Markaz>[
  // الغربية — مركز ومدن المحافظة
  Markaz('الغربية', 'طنطا', 30.786509, 31.000376),
  Markaz('الغربية', 'قطور', 30.968938, 30.957353),
  Markaz('الغربية', 'كفر الزيات', 30.828462, 30.813770),
  Markaz('الغربية', 'زفتى', 30.713342, 31.243587),
  Markaz('الغربية', 'سمنود', 30.961383, 31.241259),
  Markaz('الغربية', 'المحلة الكبرى', 30.969671, 31.168083),
  Markaz('الغربية', 'بسيون', 30.939869, 30.817583),
  Markaz('الغربية', 'السنطة', 30.748230, 31.129426),
  // باقي المحافظات — عاصمة كل محافظة
  Markaz('القاهرة', 'القاهرة', 30.044420, 31.235712),
  Markaz('الجيزة', 'الجيزة', 30.013056, 31.208853),
  Markaz('الإسكندرية', 'الإسكندرية', 31.200092, 29.918739),
  Markaz('القليوبية', 'بنها', 30.465993, 31.184831),
  Markaz('الشرقية', 'الزقازيق', 30.576538, 31.504066),
  Markaz('الدقهلية', 'المنصورة', 31.040948, 31.378470),
  Markaz('دمياط', 'دمياط', 31.417539, 31.814443),
  Markaz('كفر الشيخ', 'كفر الشيخ', 31.109096, 30.942636),
  Markaz('البحيرة', 'دمنهور', 31.042457, 30.472750),
  Markaz('بورسعيد', 'بورسعيد', 31.265289, 32.301866),
  Markaz('الإسماعيلية', 'الإسماعيلية', 30.596492, 32.271459),
  Markaz('السويس', 'السويس', 29.966790, 32.549828),
  Markaz('شمال سيناء', 'العريش', 31.132093, 33.803276),
  Markaz('جنوب سيناء', 'شرم الشيخ', 27.965420, 34.361777),
  Markaz('الفيوم', 'الفيوم', 29.308402, 30.842850),
  Markaz('بني سويف', 'بني سويف', 29.066127, 31.099385),
  Markaz('المنيا', 'المنيا', 28.087097, 30.761840),
  Markaz('أسيوط', 'أسيوط', 27.178312, 31.185926),
  Markaz('سوهاج', 'سوهاج', 26.559074, 31.695671),
  Markaz('قنا', 'قنا', 26.155061, 32.716012),
  Markaz('الأقصر', 'الأقصر', 25.687243, 32.639636),
  Markaz('أسوان', 'أسوان', 24.088938, 32.899829),
  Markaz('البحر الأحمر', 'الغردقة', 27.257896, 33.811607),
  Markaz('الوادي الجديد', 'الخارجة', 25.439039, 30.558604),
  Markaz('مطروح', 'مرسى مطروح', 31.354345, 27.237316),
];

/// Governorates in the order they appear in the list, each with its markaz.
List<({String gov, List<Markaz> items})> get markazByGov {
  final out = <({String gov, List<Markaz> items})>[];
  for (final m in markaz) {
    final i = out.indexWhere((e) => e.gov == m.gov);
    if (i < 0) {
      out.add((gov: m.gov, items: [m]));
    } else {
      out[i].items.add(m);
    }
  }
  return out;
}
