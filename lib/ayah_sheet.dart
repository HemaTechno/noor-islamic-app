import 'package:flutter/material.dart';

import 'icons.dart';
import 'quran_full.dart';
import 'tafsir.dart';
import 'theme.dart';
import 'util.dart';

/// The tafsir of one ayah, read in place: the ayah on top, the meaning under it, and the
/// name of the edition the file carries at the bottom. Offline, always.
Future<void> showAyahTafsir({
  required BuildContext context,
  required AppTheme t,
  required int surah,
  required int ayah,
  required String surahName,
  required String ayahText,
  String reciterNote = '',
}) async {
  final text = await Tafsir.forAyah(surah, ayah);
  if (!context.mounted) return;
  final label = '$surahName · آية ${ar('$ayah')}';

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (ctx) {
      final bottom = MediaQuery.of(ctx).padding.bottom;
      return Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.82),
        decoration: BoxDecoration(
          color: t.light ? const Color(0xFFFBF8EE) : const Color(0xFF0F1A15),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: t.gold.withValues(alpha: 0.45)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: t.glassBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Row(
                children: [
                  AppIcon('book', size: 18, color: t.gold),
                  const SizedBox(width: 8),
                  Text('تفسير الآية',
                      style: TextStyle(
                          color: t.text, fontSize: 16, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text(label, style: TextStyle(color: t.muted, fontSize: 12.5)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 18 + bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (ayahText.trim().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: t.gold.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: t.gold.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          ayahText,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                              fontFamily: 'AmiriQuran', color: t.text, fontSize: 20, height: 1.9),
                        ),
                      ),
                    const SizedBox(height: 14),
                    Text(
                      text.isEmpty ? 'مفيش تفسير محفوظ للآية دي.' : text,
                      textAlign: TextAlign.right,
                      style: TextStyle(color: t.text, fontSize: 15.5, height: 1.95),
                    ),
                    if (reciterNote.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(reciterNote,
                          textAlign: TextAlign.right,
                          style: TextStyle(color: t.muted, fontSize: 12)),
                    ],
                    const SizedBox(height: 16),
                    Container(height: 1, color: t.glassBorder),
                    const SizedBox(height: 10),
                    Text(
                      Tafsir.source.isEmpty ? '' : 'المصدر: ${Tafsir.source}',
                      textAlign: TextAlign.right,
                      style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// «شرح»: a short, plain answer to «الآية دي إيه؟». Which surah, which ayah of how many,
/// which juz, which page — and, when he got here from a search, why that result came up.
/// One small card, not a dashboard.
Future<void> showAyahHelp({
  required BuildContext context,
  required AppTheme t,
  required int surah,
  required int ayah,
  required String surahName,
  String ayahText = '',
  String why = '',
}) async {
  var juz = 0, page = 0, total = 0;
  for (final s in Quran.surahs) {
    if (s.n != surah) continue;
    total = s.ayahs.length;
    if (ayah - 1 >= 0 && ayah - 1 < s.juz.length) juz = s.juz[ayah - 1];
    if (ayah - 1 >= 0 && ayah - 1 < s.pages.length) page = s.pages[ayah - 1];
    break;
  }

  final facts = <({String k, String v})>[
    (k: 'السورة', v: surahName),
    (k: 'الآية', v: total > 0 ? '${ar('$ayah')} من ${ar('$total')}' : ar('$ayah')),
    if (juz > 0) (k: 'الجزء', v: ar('$juz')),
    if (page > 0) (k: 'الصفحة', v: '${ar('$page')} من ${ar('${Quran.pages.isEmpty ? mushafPages : Quran.pages.length - 1}')}'),
  ];

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.5),
    builder: (ctx) {
      final bottom = MediaQuery.of(ctx).padding.bottom;
      return Container(
        decoration: BoxDecoration(
          color: t.light ? const Color(0xFFFBF8EE) : const Color(0xFF0F1A15),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: t.gold.withValues(alpha: 0.45)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                  color: t.glassBorder, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Row(
                children: [
                  AppIcon('info', size: 18, color: t.gold),
                  const SizedBox(width: 8),
                  Text('الآية دي',
                      style: TextStyle(
                          color: t.text, fontSize: 16, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text('$surahName · ${ar('$ayah')}',
                      style: TextStyle(color: t.muted, fontSize: 12.5)),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (ayahText.trim().isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: t.gold.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: t.gold.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        ayahText,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                            fontFamily: 'AmiriQuran',
                            color: t.text,
                            fontSize: 20,
                            height: 1.9),
                      ),
                    ),
                  const SizedBox(height: 12),
                  for (final f in facts)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Text(f.k, style: TextStyle(color: t.muted, fontSize: 13)),
                          const Spacer(),
                          Text(f.v,
                              style: TextStyle(
                                  color: t.text,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  if (why.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(height: 1, color: t.glassBorder),
                    const SizedBox(height: 10),
                    Text(why,
                        textAlign: TextAlign.right,
                        style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.7)),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
