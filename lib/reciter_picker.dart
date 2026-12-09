import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'icons.dart';
import 'quran_audio.dart';
import 'theme.dart';

/// One reciter sheet for the whole app: the surah player and the ayah menu both pick from here,
/// so the voice he chooses on the mushaf is the same one the player uses.
Future<String?> showReciterPicker(BuildContext context, AppTheme t, String current) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: t.surface,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: const EdgeInsets.only(top: 14, bottom: 24),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: t.glassBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('اختر الشيخ',
                style: TextStyle(color: t.text, fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final r in reciters)
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(c).pop(r.id);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        color: r.id == current ? t.gold.withValues(alpha: 0.09) : Colors.transparent,
                        child: Row(
                          children: [
                            if (r.id == current) AppIcon('check', size: 18, color: t.gold),
                            const Spacer(),
                            Text(r.name,
                                style: TextStyle(
                                    color: r.id == current ? t.gold : t.text, fontSize: 15.5)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
