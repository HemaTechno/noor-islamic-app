import 'package:flutter/material.dart';

import '../icons.dart';
import '../theme.dart';
import 'player_designs.dart' show PlayerData, wordsOf;

/// المشغل الصغير: شريط رفيع فوق الدوك في صفحة السور، والسور بتفضل تتقري تحته.
/// لما يبقى شغال بيفتح سطر الكلمات المتزامنة، والكلمة اللي بتتقرأ بالذهبي.
class MiniPlayer extends StatelessWidget {
  final AppTheme t;
  final PlayerData d;
  final bool playing;
  const MiniPlayer({super.key, required this.t, required this.d, this.playing = false});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width * 0.92;
    return Center(
      child: Container(
        width: width,
        constraints: const BoxConstraints(maxWidth: 460),
        decoration: BoxDecoration(
          color: t.tabBg,
          borderRadius: BorderRadius.circular(ds.radiusPill - 4),
          border: Border.all(color: t.glassBorder),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 6)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(ds.radiusPill - 4),
          child: Stack(
            children: [
              // اسم السورة محفور ورا الشريط، زي ما هو محفور ورا النص في الشاشة الكبيرة.
              Positioned(
                right: -4,
                top: -18,
                child: Text(
                  d.surahName,
                  style: TextStyle(
                    fontFamily: 'Ruqaa',
                    fontSize: 64,
                    height: 1,
                    color: t.gold.withValues(alpha: 0.08),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 10, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(d.surahName,
                                style: TextStyle(
                                    fontFamily: 'Ruqaa', color: t.gold, fontSize: 17)),
                            Text(d.reciterName,
                                style: TextStyle(
                                    fontFamily: 'UI', color: t.muted, fontSize: 10.5)),
                          ],
                        ),
                        const Spacer(),
                        _tap(AppIcon('skipPrev', size: 15, color: t.text), t, 30),
                        const SizedBox(width: 8),
                        _tap(AppIcon(playing ? 'pause' : 'play',
                            size: 17, color: t.bgTop), t, 40, solid: true),
                        const SizedBox(width: 8),
                        _tap(AppIcon('skipNext', size: 15, color: t.text), t, 30),
                        const SizedBox(width: 8),
                        _tap(AppIcon('download', size: 15, color: t.muted), t, 30),
                      ],
                    ),
                    if (playing) ...[
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 40,
                        width: double.infinity,
                        child: ClipRect(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: wordsOf(d, t.text, t.gold, 15.5,
                                align: TextAlign.start, height: 1.5, maxLines: 1),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: Stack(
                              children: [
                                Container(height: 3, color: t.text.withValues(alpha: 0.12)),
                                FractionallySizedBox(
                                  widthFactor: playing ? d.progress : 0,
                                  child: Container(height: 3, color: t.gold),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(d.remaining,
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                                fontFamily: 'UI',
                                color: t.muted,
                                fontSize: 10.5,
                                fontFeatures: const [FontFeature.tabularFigures()])),
                      ],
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

  Widget _tap(Widget child, AppTheme t, double size, {bool solid = false}) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: solid ? t.gold : t.glass,
          border: Border.all(color: solid ? t.gold : t.glassBorder),
          boxShadow: solid
              ? [BoxShadow(color: t.gold.withValues(alpha: 0.35), blurRadius: 16, spreadRadius: 1)]
              : null,
        ),
        child: Center(child: child),
      );
}
