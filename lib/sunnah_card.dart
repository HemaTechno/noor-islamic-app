import 'package:flutter/material.dart';

import 'icons.dart';
import 'theme.dart';
import 'widgets.dart';

/// One row of a sunnah prayer: what it is, how many rak'ahs, and a tick.
class SunnahRow {
  const SunnahRow(this.key, this.name, this.count);
  final String key;
  final String name;
  final int count;
}

/// The rawatib around each fard, plus witr, duha and tahajjud.
const sunnahRows = <SunnahRow>[
  SunnahRow('raw-fajr', 'سنة الفجر', 2),
  SunnahRow('raw-dhuhr-before', 'سنة الظهر القبلية', 4),
  SunnahRow('raw-dhuhr-after', 'سنة الظهر البعدية', 2),
  SunnahRow('raw-maghrib', 'سنة المغرب', 2),
  SunnahRow('raw-isha', 'سنة العشاء', 2),
  SunnahRow('witr', 'الوتر', 3),
  SunnahRow('duha', 'الضحى', 2),
  SunnahRow('tahajjud', 'التهجد', 2),
];

/// السنن — ticked off like the fard prayers, but without the "not yet" lock: a sunnah is
/// between the person and their Lord, so nothing here argues with them.
class SunnahCard extends StatelessWidget {
  const SunnahCard({super.key, required this.t, required this.isDone, required this.onToggle});

  final AppTheme t;
  final bool Function(String key) isDone;
  final void Function(String key) onToggle;

  @override
  Widget build(BuildContext context) {
    final done = sunnahRows.where((r) => isDone(r.key)).length;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Glass(
        t: t,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppIcon('sparkles', size: 17, color: t.gold),
                const SizedBox(width: 8),
                Text('السنن',
                    style: TextStyle(color: t.gold, fontSize: 14.5, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('${_ar(done)} من ${_ar(sunnahRows.length)}',
                    style: TextStyle(color: t.muted, fontSize: 11.5)),
              ],
            ),
            const SizedBox(height: 8),
            for (final r in sunnahRows) _row(r),
          ],
        ),
      ),
    );
  }

  Widget _row(SunnahRow r) {
    final on = isDone(r.key);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onToggle(r.key),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? t.primary : Colors.transparent,
                border: Border.all(color: on ? t.primary : t.glassBorder, width: 1.4),
              ),
              child: Center(
                child: on
                    ? const AppIcon('check', size: 13, color: Colors.white, stroke: 2.6)
                    : const SizedBox(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(r.name,
                  style: TextStyle(
                      color: on ? t.muted : t.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
            ),
            Text('${_ar(r.count)} ركعة',
                style: TextStyle(color: t.muted, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}

String _ar(int n) => String.fromCharCodes(
    n.toString().split('').map((d) => 0x0660 + int.parse(d)));
