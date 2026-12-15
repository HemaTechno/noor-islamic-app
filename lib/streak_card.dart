import 'package:flutter/material.dart';

import 'design.dart';
import 'streak.dart';
import 'theme.dart';

/// كارت الاستريك اللي بيتشارك (٩:١٦). غامق زي التطبيق، ونفس العيلة:
/// ذهبي + Rakkas للاسم + Saira للأرقام + الموجة الزمردي-ذهبي.
class StreakCard extends StatelessWidget {
  final AppTheme t;
  final Streak s;
  final String dateLine;
  const StreakCard({super.key, required this.t, required this.s, required this.dateLine});

  @override
  Widget build(BuildContext context) {
    final days = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];
    return Container(
      width: 340,
      height: 604,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFF0C1216), const Color(0xFF080B0E)],
        ),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
        child: Column(
          children: [
            Text(
              'بصيرة',
              style: TextStyle(
                fontFamily: 'Rakkas',
                fontSize: 40,
                height: 1.1,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text('استريكك اليومي', style: TextStyle(fontSize: 11.5, color: t.muted)),
            const SizedBox(height: 10),
            Container(
              height: 1,
              width: 90,
              color: t.gold.withValues(alpha: 0.45),
            ),
            const Spacer(),
            SizedBox(
              width: 190,
              height: 190,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 190,
                    height: 190,
                    child: CircularProgressIndicator(
                      value: (s.today / 5).clamp(0.0, 1.0),
                      strokeWidth: 12,
                      backgroundColor: Colors.white.withValues(alpha: 0.10),
                      valueColor: AlwaysStoppedAnimation(t.gold),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${s.today}/5',
                        style: const TextStyle(
                          fontFamily: 'SairaCondensed',
                          fontSize: 62,
                          height: 1,
                          color: Color(0xFFD9B36A),
                        ),
                      ),
                      Text('صلوات النهارده',
                          style: TextStyle(fontSize: 10.5, color: t.muted)),
                    ],
                  ),
                ],
              ),
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 7; i++) ...[
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: s.week[i]
                          ? t.gold
                          : Colors.white.withValues(alpha: 0.10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      days[i],
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: s.week[i] ? const Color(0xFF0A0D11) : t.muted,
                      ),
                    ),
                  ),
                  if (i < 6) const SizedBox(width: 6),
                ],
              ],
            ),
            const SizedBox(height: 18),
            Text(
              '${s.current} يوم متواصل',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: t.gold,
              ),
            ),
            const SizedBox(height: 4),
            Text(dateLine, style: TextStyle(fontSize: 11, color: t.muted)),
            const Spacer(),
            const WaveDivider(height: 16),
            const SizedBox(height: 8),
            Text('بصيرة · قرآن وأذكار',
                style: TextStyle(fontSize: 12, color: Colors.white)),
            const SizedBox(height: 2),
            Text('مجاني · بدون إعلانات · بدون إنترنت',
                style: TextStyle(fontSize: 9.5, color: t.muted)),
          ],
        ),
      ),
    );
  }
}
