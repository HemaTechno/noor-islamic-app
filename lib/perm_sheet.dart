import 'package:flutter/material.dart';

import 'icons.dart';
import 'notifications.dart';
import 'theme.dart';

/// Says why the adhan needs notifications and exact alarms before the two system dialogs,
/// so they arrive with a reason instead of out of nowhere.
Future<void> showPermissionSheet(BuildContext context, AppTheme t) async {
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
                child: Text('عشان الأذان يوصل في وقته',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.text, fontSize: 17, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'التطبيق محتاج إذن الإشعارات عشان ينبّهك للأذان، وإذن المنبّهات الدقيقة عشان الوقت ما يتأخرش دقيقة أو دقيقتين. '
            'الصوت والحساب شغالين أوفلاين، والأذكار والقرآن مش محتاجين أي إذن.',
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
              child: Text('فعّل الإشعارات',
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
  if (ok == true) {
    await Notify.askPermission();
    await Notify.askExact();
  }
}
