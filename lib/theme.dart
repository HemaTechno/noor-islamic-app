import 'package:flutter/material.dart';

/// The same eight palettes as the app on `main` (src/theme.ts), value for value.
class AppTheme {
  final String id;
  final String name;
  final bool light;
  final Color bgTop, bgMid, bgBottom;
  final Color primary, gold, text, muted;
  final Color glass, glassStrong, glassBorder, glassEdge, card, tabBg;
  final Color orb1, orb2, orb3;

  const AppTheme({
    required this.id,
    required this.name,
    required this.bgTop,
    required this.bgMid,
    required this.bgBottom,
    required this.primary,
    required this.gold,
    required this.orb1,
    required this.orb2,
    required this.orb3,
    required this.glass,
    required this.glassStrong,
    required this.glassBorder,
    required this.glassEdge,
    required this.card,
    required this.tabBg,
    required this.text,
    required this.muted,
    this.light = false,
  });

  /// Tinted from the theme's own background so cards and both bars always match.
  Color get surface => light ? const Color(0xFFFFFFFF) : bgMid;
}

Color _hex(String s, [double a = 1]) {
  final h = s.replaceFirst('#', '');
  final r = int.parse(h.substring(0, 2), radix: 16);
  final g = int.parse(h.substring(2, 4), radix: 16);
  final b = int.parse(h.substring(4, 6), radix: 16);
  return Color.fromRGBO(r, g, b, a);
}

AppTheme _dark({
  required String id,
  required String name,
  required String bgTop,
  required String bgMid,
  required String bgBottom,
  required String primary,
  required String gold,
  required String orb1,
  required String orb2,
  required String orb3,
  String glass = 'rgba(255,255,255,0.09)',
  String glassStrong = 'rgba(255,255,255,0.16)',
  String glassBorder = 'rgba(255,255,255,0.22)',
  String glassEdge = 'rgba(255,255,255,0.4)',
  String text = '#F7F5EC',
  String muted = 'rgba(247,245,236,0.62)',
}) {
  final mid = _hex(bgMid);
  return AppTheme(
    id: id,
    name: name,
    bgTop: _hex(bgTop),
    bgMid: mid,
    bgBottom: _hex(bgBottom),
    primary: _hex(primary),
    gold: _hex(gold),
    text: _hex(text),
    muted: _rgba(muted),
    glass: _rgba(glass),
    glassStrong: _rgba(glassStrong),
    glassBorder: _rgba(glassBorder),
    glassEdge: _rgba(glassEdge),
    card: mid.withValues(alpha: 0.78),
    tabBg: mid.withValues(alpha: 0.97),
    orb1: _rgba(orb1),
    orb2: _rgba(orb2),
    orb3: _rgba(orb3),
  );
}

Color _rgba(String v) {
  final m = RegExp(r'rgba?\(([\d.]+),\s*([\d.]+),\s*([\d.]+)(?:,\s*([\d.]+))?\)').firstMatch(v);
  if (m == null) return _hex(v);
  final r = double.parse(m.group(1)!);
  final g = double.parse(m.group(2)!);
  final b = double.parse(m.group(3)!);
  final a = double.parse(m.group(4) ?? '1');
  return Color.fromRGBO(r.round(), g.round(), b.round(), a);
}

final themes = <AppTheme>[
  _dark(
    id: 'nest', name: 'الليل',
    bgTop: '#0A0D11', bgMid: '#0C1216', bgBottom: '#080B0E',
    primary: '#3FA98C', gold: '#D9B36A',
    glass: 'rgba(255,255,255,0.055)', glassStrong: 'rgba(255,255,255,0.10)',
    glassBorder: 'rgba(255,255,255,0.14)', glassEdge: 'rgba(255,255,255,0.26)',
    text: '#F4F2EA', muted: '#9AA3A0',
    orb1: 'rgba(63,169,140,0.20)', orb2: 'rgba(217,179,106,0.12)', orb3: 'rgba(70,100,140,0.12)',
  ),
  _dark(
    id: 'emerald', name: 'زمردي',
    bgTop: '#06201C', bgMid: '#0B2B3A', bgBottom: '#0A1530',
    primary: '#2FBF9B', gold: '#F0CF6B',
    orb1: 'rgba(47,191,155,0.35)', orb2: 'rgba(240,207,107,0.16)', orb3: 'rgba(90,110,255,0.18)',
  ),
  _dark(
    id: 'night', name: 'ليل أزرق',
    bgTop: '#0A0F24', bgMid: '#111A3C', bgBottom: '#1A1245',
    primary: '#8B7BFF', gold: '#FFD479',
    orb1: 'rgba(139,123,255,0.35)', orb2: 'rgba(255,212,121,0.14)', orb3: 'rgba(60,140,255,0.2)',
  ),
  _dark(
    id: 'royal', name: 'بنفسجي',
    bgTop: '#1A0B2E', bgMid: '#2A1250', bgBottom: '#120A2A',
    primary: '#B07CFF', gold: '#F5D77A',
    orb1: 'rgba(176,124,255,0.38)', orb2: 'rgba(245,215,122,0.14)', orb3: 'rgba(255,100,180,0.16)',
  ),
  _dark(
    id: 'gold', name: 'ذهبي',
    bgTop: '#1B1405', bgMid: '#2A1E08', bgBottom: '#120D04',
    primary: '#E8B53A', gold: '#FFE08A',
    orb1: 'rgba(232,181,58,0.3)', orb2: 'rgba(255,140,60,0.14)', orb3: 'rgba(255,224,138,0.1)',
  ),
  _dark(
    id: 'rose', name: 'وردي',
    bgTop: '#2A0A16', bgMid: '#3A1022', bgBottom: '#1A0710',
    primary: '#FF7A9C', gold: '#FFD6A0',
    orb1: 'rgba(255,122,156,0.32)', orb2: 'rgba(255,214,160,0.12)', orb3: 'rgba(200,80,255,0.14)',
  ),
  _dark(
    id: 'amoled', name: 'أسود',
    bgTop: '#000000', bgMid: '#050505', bgBottom: '#000000',
    primary: '#3DDC97', gold: '#F0CF6B',
    glass: 'rgba(255,255,255,0.07)',
    orb1: 'rgba(61,220,151,0.12)', orb2: 'rgba(240,207,107,0.06)', orb3: 'rgba(90,110,255,0.08)',
  ),
  const AppTheme(
    id: 'light', name: 'فاتح', light: true,
    bgTop: Color(0xFFF4F1E8), bgMid: Color(0xFFEAF3EF), bgBottom: Color(0xFFE3ECF5),
    primary: Color(0xFF0E7A5A), gold: Color(0xFF8A5F00),
    text: Color(0xFF14231F), muted: Color(0xB314231F),
    glass: Color(0xB3FFFFFF), glassStrong: Color(0xE6FFFFFF),
    glassBorder: Color(0x14000000), glassEdge: Color(0xFFFFFFFF),
    card: Color(0xD1FFFFFF), tabBg: Color(0xEBFFFFFF),
    orb1: Color(0x402FBF9B), orb2: Color(0x4DF0CF6B), orb3: Color(0x1F5A6EFF),
  ),
  _dark(
    id: 'turquoise', name: 'فيروزي',
    bgTop: '#05201F', bgMid: '#0A3033', bgBottom: '#04181A',
    primary: '#2FBFC0', gold: '#E8D08A',
    orb1: 'rgba(47,191,192,0.30)', orb2: 'rgba(232,208,138,0.14)', orb3: 'rgba(60,140,255,0.12)',
  ),
  _dark(
    id: 'navy', name: 'كحلي',
    bgTop: '#070E1E', bgMid: '#0E1A33', bgBottom: '#050A14',
    primary: '#4C7DF0', gold: '#E7C877',
    orb1: 'rgba(76,125,240,0.30)', orb2: 'rgba(231,200,119,0.12)', orb3: 'rgba(140,90,255,0.16)',
  ),
  _dark(
    id: 'maroon', name: 'عنابي',
    bgTop: '#1C0710', bgMid: '#2A0C18', bgBottom: '#12050B',
    primary: '#C24B63', gold: '#E9BE7E',
    orb1: 'rgba(194,75,99,0.28)', orb2: 'rgba(233,190,126,0.12)', orb3: 'rgba(255,140,90,0.12)',
  ),
  _dark(
    id: 'olive', name: 'زيتوني',
    bgTop: '#10140A', bgMid: '#1A2110', bgBottom: '#0A0D06',
    primary: '#8AA24B', gold: '#E3C97E',
    orb1: 'rgba(138,162,75,0.26)', orb2: 'rgba(227,201,126,0.12)', orb3: 'rgba(90,120,60,0.16)',
  ),
  _dark(
    id: 'charcoal', name: 'فحمي',
    bgTop: '#141414', bgMid: '#1C1C1C', bgBottom: '#0C0C0C',
    primary: '#A6ACB2', gold: '#D9B36A',
    orb1: 'rgba(166,172,178,0.14)', orb2: 'rgba(217,179,106,0.10)', orb3: 'rgba(255,255,255,0.05)',
  ),
  const AppTheme(
    id: 'sand', name: 'رملي', light: true,
    bgTop: Color(0xFFF6F1E6), bgMid: Color(0xFFEFE6D5), bgBottom: Color(0xFFE7DCC7),
    primary: Color(0xFF9A7B2E), gold: Color(0xFF8A5F00),
    text: Color(0xFF241F16), muted: Color(0xB3241F16),
    glass: Color(0xB3FFFFFF), glassStrong: Color(0xE6FFFFFF),
    glassBorder: Color(0x14000000), glassEdge: Color(0xFFFFFFFF),
    card: Color(0xD9FFFFFF), tabBg: Color(0xEEFFFFFF),
    orb1: Color(0x3FD9B36A), orb2: Color(0x2E3FA98C), orb3: Color(0x1F8A5F00),
  ),
];

AppTheme themeById(String id) => themes.firstWhere((t) => t.id == id, orElse: () => themes.first);

/// الثيم بعد تعديلات الشخص: الأكسنت والذهبي والخلفية والخط. أي مفتاح مش موجود
/// بيرجع للون الثيم الأصلي، فالتعديل بيبقى على اللي الشخص غيّره بس.
AppTheme themedTheme(String id, Map<String, Map<String, String>> edits) {
  final base = themeById(id);
  final e = edits[id];
  if (e == null || e.isEmpty) return base;
  Color pick(String k, Color fallback) {
    final v = e[k];
    if (v == null || v.isEmpty) return fallback;
    try {
      return _hex(v);
    } catch (_) {
      return fallback;
    }
  }

  final mid = pick('bg', base.bgMid);
  return AppTheme(
    id: base.id,
    name: base.name,
    light: base.light,
    bgTop: pick('bgTop', base.bgTop),
    bgMid: mid,
    bgBottom: pick('bgBottom', base.bgBottom),
    primary: pick('primary', base.primary),
    gold: pick('gold', base.gold),
    text: pick('text', base.text),
    muted: base.muted,
    glass: base.glass,
    glassStrong: base.glassStrong,
    glassBorder: base.glassBorder,
    glassEdge: base.glassEdge,
    card: base.light ? const Color(0xFFFFFFFF) : mid.withValues(alpha: 0.78),
    tabBg: pick('tabBg', base.tabBg),
    orb1: base.orb1,
    orb2: base.orb2,
    orb3: base.orb3,
  );
}

/// One design system: spacing / radius tokens shared by every screen.
class ds {
  static const double radius = 24;
  static const double radiusSm = 16;
  static const double radiusPill = 28;
  static const double pad = 16;
  static const double gap = 12;
  static const double bar = 60;
}
