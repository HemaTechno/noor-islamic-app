import 'package:flutter/material.dart';

import 'icons.dart';
import 'notifications.dart';
import 'power.dart';
import 'theme.dart';

/// Asks for each thing the adhan needs, one at a time and only when it is actually missing:
/// a reason sheet first, then the one system dialog it belongs to. Nothing is asked in a burst
/// and nothing already granted is asked again.
Future<void> showPermissionSheet(BuildContext context, AppTheme t) async {
  if (!await Notify.notificationsAllowed()) {
    if (!context.mounted) return;
    final ok = await _ask(
      context,
      t,
      'عشان الأذان يوصل في وقته',
      'التطبيق محتاج إذن الإشعارات عشان ينبّهك للأذان والإقامة. '
          'الصوت والحساب شغالين أوفلاين، والأذكار والقرآن مش محتاجين أي إذن.',
      'فعّل الإشعارات',
    );
    if (ok) await Notify.askPermission();
  }
  if (!await Notify.exactAllowed()) {
    if (!context.mounted) return;
    final ok = await _ask(
      context,
      t,
      'خطوة كمان: المنبهات الدقيقة',
      'أندرويد بيأخر الإشعارات العادية دقيقة أو دقيقتين عشان يوفّر البطارية. '
          'إذن المنبهات الدقيقة بيخلي الأذان يجي في نفس الدقيقة. هتفتحلك شاشة الإعدادات، فعّل «المنبهات والتذكيرات».',
      'افتح الإعدادات',
    );
    if (ok) await Notify.askExact();
  }
  if (!await powerUnrestricted()) {
    if (!context.mounted) return;
    final ok = await _ask(
      context,
      t,
      'خطوة كمان: الشغل في الخلفية',
      'عشان الأذان والتلاوة ما يتقطعوش لما الشاشة تقفل. على هواوي كمان خلّي «بصيرة» مسموح في '
          'الإعدادات › البطارية › تشغيل التطبيقات في الخلفية.',
      'اسمح لبصيرة',
    );
    if (ok) await requestPowerExemption();
  }
  if (!await overlayAllowed()) {
    if (!context.mounted) return;
    final ok = await _ask(
      context,
      t,
      'الظهور فوق التطبيقات',
      'عشان شاشة الأذان تطلع فوق أي تطبيق تاني وقت الصلاة، حتى لو كنت بتعمل حاجة. '
          'هتفتحلك شاشة الإعدادات، فعّل «الظهور فوق التطبيقات» لبصيرة.',
      'افتح الإعدادات',
    );
    if (ok) await requestOverlay();
  }
}

Future<bool> _ask(
  BuildContext context,
  AppTheme t,
  String title,
  String body,
  String cta,
) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (c) => Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: t.glassBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.gold.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: AppIcon('bell', size: 20, color: t.gold),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.text, fontSize: 17, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            body,
            textAlign: TextAlign.right,
            style: TextStyle(color: t.muted, fontSize: 13.5, height: 1.8),
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: () => Navigator.of(c).pop(true),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 15),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: t.gold, borderRadius: BorderRadius.circular(17)),
              child: Text(cta,
                  style: TextStyle(color: t.bgTop, fontSize: 15.5, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => Navigator.of(c).pop(false),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              alignment: Alignment.center,
              child: Text('مش دلوقتي، ممكن من الإعدادات',
                  style: TextStyle(color: t.muted, fontSize: 13.5)),
            ),
          ),
        ],
      ),
    ),
  );
  return ok == true;
}
