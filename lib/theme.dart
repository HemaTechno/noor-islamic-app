import 'package:flutter/material.dart';

/// Same palettes as the app he approved. Any shape works with any theme.
class AppTheme {
  final String id;
  final String name;
  final bool light;
  final Color bgTop, bgMid, bgBottom, primary, gold, text, muted;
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
    required this.tabBg,
    this.light = false,
    this.text = const Color(0xFFF4F2EA),
    this.muted = const Color(0xFF9AA3A0),
    this.glass = const Color(0x0EFFFFFF),
    this.glassStrong = const Color(0x1AFFFFFF),
    this.glassBorder = const Color(0x24FFFFFF),
    this.glassEdge = const Color(0x66FFFFFF),
    this.card = const Color(0xC70C1216),
  });

  Color get soft => Color.alphaBlend(primary.withValues(alpha: 0.18), bgMid);
}

const themes = <AppTheme>[
  AppTheme(
    id: 'nest', name: 'الليل',
    bgTop: Color(0xFF0A0D11), bgMid: Color(0xFF0C1216), bgBottom: Color(0xFF080B0E),
    primary: Color(0xFF3FA98C), gold: Color(0xFFD9B36A),
    orb1: Color(0x333FA98C), orb2: Color(0x1FD9B36A), orb3: Color(0x1F46648C),
    tabBg: Color(0xF00E1316), card: Color(0xC70C1216),
  ),
  AppTheme(
    id: 'emerald', name: 'زمردي',
    bgTop: Color(0xFF06201C), bgMid: Color(0xFF0B2B3A), bgBottom: Color(0xFF0A1530),
    primary: Color(0xFF2FBF9B), gold: Color(0xFFF0CF6B),
    orb1: Color(0x592FBF9B), orb2: Color(0x29F0CF6B), orb3: Color(0x2E5A6EFF),
    tabBg: Color(0xEB0B2B3A), card: Color(0xC70B2B3A),
  ),
  AppTheme(
    id: 'night', name: 'ليل أزرق',
    bgTop: Color(0xFF0A0F24), bgMid: Color(0xFF111A3C), bgBottom: Color(0xFF1A1245),
    primary: Color(0xFF8B7BFF), gold: Color(0xFFFFD479),
    orb1: Color(0x598B7BFF), orb2: Color(0x24FFD479), orb3: Color(0x333C8CFF),
    tabBg: Color(0xF0111A3C), card: Color(0xC7111A3C),
  ),
  AppTheme(
    id: 'royal', name: 'بنفسجي',
    bgTop: Color(0xFF1A0B2E), bgMid: Color(0xFF2A1250), bgBottom: Color(0xFF120A2A),
    primary: Color(0xFFB07CFF), gold: Color(0xFFF5D77A),
    orb1: Color(0x61B07CFF), orb2: Color(0x24F5D77A), orb3: Color(0x29FF64B4),
    tabBg: Color(0xF02A1250), card: Color(0xC72A1250),
  ),
  AppTheme(
    id: 'gold', name: 'ذهبي',
    bgTop: Color(0xFF1B1405), bgMid: Color(0xFF2A1E08), bgBottom: Color(0xFF120D04),
    primary: Color(0xFFE8B53A), gold: Color(0xFFFFE08A),
    orb1: Color(0x4DE8B53A), orb2: Color(0x24FF8C3C), orb3: Color(0x1AFFE08A),
    tabBg: Color(0xF02A1E08), card: Color(0xC72A1E08),
  ),
  AppTheme(
    id: 'rose', name: 'وردي',
    bgTop: Color(0xFF2A0A16), bgMid: Color(0xFF3A1022), bgBottom: Color(0xFF1A0710),
    primary: Color(0xFFFF7A9C), gold: Color(0xFFFFD6A0),
    orb1: Color(0x52FF7A9C), orb2: Color(0x1FFFD6A0), orb3: Color(0x24C850FF),
    tabBg: Color(0xF03A1022), card: Color(0xC73A1022),
  ),
  AppTheme(
    id: 'amoled', name: 'أسود',
    bgTop: Color(0xFF000000), bgMid: Color(0xFF050505), bgBottom: Color(0xFF000000),
    primary: Color(0xFF3DDC97), gold: Color(0xFFF0CF6B),
    orb1: Color(0x1F3DDC97), orb2: Color(0x0FF0CF6B), orb3: Color(0x145A6EFF),
    tabBg: Color(0xF50C0C0C), card: Color(0xC70A0A0A),
  ),
  AppTheme(
    id: 'light', name: 'فاتح', light: true,
    bgTop: Color(0xFFF4F1E8), bgMid: Color(0xFFEAF3EF), bgBottom: Color(0xFFE3ECF5),
    primary: Color(0xFF17936F), gold: Color(0xFF9A6B00),
    text: Color(0xFF14231F), muted: Color(0x9914231F),
    glass: Color(0xB3FFFFFF), glassStrong: Color(0xE6FFFFFF),
    glassBorder: Color(0x14000000), glassEdge: Color(0xFFFFFFFF),
    card: Color(0xD1FFFFFF), tabBg: Color(0xF2FFFFFF),
    orb1: Color(0x402FBF9B), orb2: Color(0x4DF0CF6B), orb3: Color(0x1F5A6EFF),
  ),
];

AppTheme themeById(String id) => themes.firstWhere((t) => t.id == id, orElse: () => themes.first);

/// One design system: spacing / radius tokens shared by every screen.
class ds {
  static const double radius = 24;
  static const double radiusSm = 16;
  static const double radiusPill = 28;
  static const double pad = 16;
  static const double gap = 12;
  static const double bar = 60;
}

const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

String ar(String s) {
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = '0123456789'.indexOf(ch);
    b.write(i >= 0 ? arabicDigits[i] : ch);
  }
  return b.toString();
}
