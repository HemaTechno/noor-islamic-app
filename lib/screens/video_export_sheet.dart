import 'package:flutter/material.dart';

import '../icons.dart';
import '../theme.dart';
import '../util.dart';

/// «حفظ فيديو»: بيختار من آية لإيه قبل ما الفيديو يتعمل.
/// شريط أرقام الآيات هو الاختيار نفسه: أول ضغطة تحدد «من»، والتانية «إلى»،
/// واللي بينهم بيتلوّن بالذهبي. تحتهم ملخص بالمدة التقريبية وزرار الحفظ.
class VideoExportSheet extends StatefulWidget {
  final AppTheme t;
  final String surahName;
  final String reciterName;
  final int ayahCount;
  final int from;
  final int to;

  /// مدة كل آية بالثواني التقريبية، لو معروفة. بتتحسب من التلاوة بعد التنزيل.
  final double Function(int ayah)? secondsOf;
  final void Function(int from, int to)? onExport;
  final VoidCallback? onClose;

  const VideoExportSheet({
    super.key,
    required this.t,
    required this.surahName,
    required this.reciterName,
    required this.ayahCount,
    this.from = 1,
    this.to = 1,
    this.secondsOf,
    this.onExport,
    this.onClose,
  });

  @override
  State<VideoExportSheet> createState() => _VideoExportSheetState();
}

class _VideoExportSheetState extends State<VideoExportSheet> {
  late int a = widget.from;
  late int b = widget.to;

  void _tap(int n) {
    setState(() {
      // الضغط الأول بيحدد البداية، والتاني النهاية. لو النهاية قبل البداية بيتقلبوا.
      if (n == a && n == b) return;
      if (n < a) {
        b = a;
        a = n;
      } else if (n < b) {
        // جوه المدى: نقرّب الطرف الأقرب
        if (n - a <= b - n) {
          a = n;
        } else {
          b = n;
        }
      } else if (n == b) {
        return;
      } else {
        b = n;
      }
    });
  }

  String get _length {
    final n = b - a + 1;
    final f = widget.secondsOf;
    if (f == null) return '${ar(n)} ${n == 1 ? 'آية' : 'آيات'}';
    var s = 0.0;
    for (var i = a; i <= b; i++) {
      s += f(i);
    }
    final mm = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).round().toString().padLeft(2, '0');
    return '${ar(n)} ${n == 1 ? 'آية' : 'آيات'} · حوالي ${ar('$mm:$ss')}';
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.78,
      ),
      decoration: BoxDecoration(
        color: t.light ? const Color(0xFFFBF8EE) : const Color(0xFF0F1A15),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(ds.radius),
        ),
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
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
            child: Row(
              children: [
                AppIcon('download', size: 18, color: t.gold),
                const SizedBox(width: 8),
                Text(
                  'حفظ فيديو',
                  style: TextStyle(
                    color: t.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'سورة ${widget.surahName}',
                        style: TextStyle(
                          color: t.gold,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(
                        text: ' · ${ar(widget.ayahCount)} آية',
                        style: TextStyle(color: t.muted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: widget.onClose,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.glass,
                      border: Border.all(color: t.glassBorder),
                    ),
                    child: Center(
                      child: AppIcon('close', size: 12, color: t.muted),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 16 + bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: _field('من آية', a)),
                      const SizedBox(width: 10),
                      Expanded(child: _field('إلى آية', b)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 206),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (var i = 1; i <= widget.ayahCount; i++) _chip(i),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      AppIcon('volume', size: 13, color: t.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${widget.reciterName} · ${_length}',
                          style: TextStyle(color: t.muted, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: () => widget.onExport?.call(a, b),
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        color: t.gold,
                        borderRadius: BorderRadius.circular(ds.radiusPill),
                        boxShadow: [
                          BoxShadow(
                            color: t.gold.withValues(alpha: 0.32),
                            blurRadius: 20,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AppIcon('download', size: 17, color: t.bgTop),
                          const SizedBox(width: 8),
                          Text(
                            'احفظ الفيديو',
                            style: TextStyle(
                              color: t.bgTop,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, int n) {
    final t = widget.t;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
      decoration: BoxDecoration(
        color: t.gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(ds.radiusSm),
        border: Border.all(color: t.gold.withValues(alpha: 0.42)),
      ),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: t.muted, fontSize: 11.5)),
          const Spacer(),
          Text(
            ar(n),
            style: TextStyle(
              color: t.gold,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(int i) {
    final t = widget.t;
    final edge = i == a || i == b;
    final inside = i > a && i < b;
    return GestureDetector(
      onTap: () => _tap(i),
      child: Container(
        width: 34,
        height: 32,
        decoration: BoxDecoration(
          color: edge
              ? t.gold
              : (inside ? t.gold.withValues(alpha: 0.16) : t.glass),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: edge
                ? t.gold
                : (inside ? t.gold.withValues(alpha: 0.45) : t.glassBorder),
          ),
        ),
        child: Center(
          child: Text(
            ar(i),
            style: TextStyle(
              color: edge
                  ? t.bgTop
                  : (inside ? t.gold : t.text.withValues(alpha: 0.75)),
              fontSize: 12.5,
              fontWeight: edge ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}
