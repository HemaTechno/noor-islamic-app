import 'package:flutter/material.dart';

import 'icons.dart';
import 'notifications.dart';
import 'power.dart';
import 'theme.dart';

/// The state of the four things the adhan needs, plus two system pages that always open.
/// It is a status sheet first: it shows every permission with its real state, so pressing it
/// when everything is already granted still tells him something instead of doing nothing.
Future<void> showPermissionSheet(BuildContext context, AppTheme t) async {
  final n = await Notify.notificationsAllowed();
  final e = await Notify.exactAllowed();
  final p = await powerUnrestricted();
  final o = await overlayAllowed();
  if (!context.mounted) return;
  final act = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (c) =>
        _StatusSheet(t: t, notif: n, exact: e, power: p, overlay: o),
  );
  if (act == null) return;
  switch (act) {
    case 'notif':
      await Notify.askPermission();
      // أندرويد ١٣ مابيرجعش يسأل تاني بعد الرفض، فبنفتح شاشة النظام على طول.
      if (!await Notify.notificationsAllowed()) await openNotifSettings();
      break;
    case 'exact':
      await Notify.askExact();
      break;
    case 'power':
      await requestPowerExemption();
      break;
    case 'overlay':
      await requestOverlay();
      break;
    case 'sysNotif':
      await openNotifSettings();
      break;
    case 'sysApp':
      await openAppSettings();
      break;
  }
}

/// نتيجة تجربة الإشعار: الرسالة زي ما هي، وزرّين للنظام لو الإشعار ما بانش.
Future<void> showNotifResultSheet(BuildContext context, AppTheme t, String msg) async {
  final act = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (c) => Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
      decoration: BoxDecoration(
        color: Color.alphaBlend(t.card, t.bgTop),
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
                child: Text(
                  'تجربة الإشعار',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.text, fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            msg,
            textAlign: TextAlign.right,
            style: TextStyle(color: t.muted, fontSize: 13.5, height: 1.8),
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () => Navigator.of(c).pop('sysNotif'),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: t.gold, borderRadius: BorderRadius.circular(17)),
              child: Text('إعدادات إشعارات التطبيق',
                  style: TextStyle(color: t.bgTop, fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () => Navigator.of(c).pop(),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              alignment: Alignment.center,
              child: Text('تمام', style: TextStyle(color: t.muted, fontSize: 13.5)),
            ),
          ),
        ],
      ),
    ),
  );
  if (act == 'sysNotif') await openNotifSettings();
}

class _StatusSheet extends StatelessWidget {
  const _StatusSheet({
    required this.t,
    required this.notif,
    required this.exact,
    required this.power,
    required this.overlay,
  });

  final AppTheme t;
  final bool notif;
  final bool exact;
  final bool power;
  final bool overlay;

  @override
  Widget build(BuildContext context) {
    final rows = <({String title, String body, bool ok, String act})>[
      (
        title: 'إذن الإشعارات',
        body: notif
            ? 'مفتوح — بصيرة تقدر تنبّهك.'
            : 'مقفول — من غيره مفيش تنبيه للأذان.',
        ok: notif,
        act: 'notif',
      ),
      (
        title: 'المنبهات الدقيقة',
        body: exact
            ? 'مفتوح — الأذان بيجي في نفس الدقيقة.'
            : 'مقفول — أندرويد بيأخر التنبيه دقيقة أو دقيقتين.',
        ok: exact,
        act: 'exact',
      ),
      (
        title: 'الشغل في الخلفية',
        body: power
            ? 'مسموح — التلاوة والأذان مش هيتقطعوا.'
            : 'ممنوع — هواوي بيوقف التطبيق لما الشاشة تقفل.',
        ok: power,
        act: 'power',
      ),
      (
        title: 'الظهور فوق التطبيقات',
        body: overlay
            ? 'مسموح — شاشة الأذان تطلع فوق أي تطبيق.'
            : 'ممنوع — شاشة الأذان مش هتطلع فوق تطبيق تاني.',
        ok: overlay,
        act: 'overlay',
      ),
    ];
    final allOk = notif && exact && power && overlay;
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
      decoration: BoxDecoration(
        // مش شفاف: الشيت ده بيتقرأ سطر سطر، والنص اللي وراه بيلخبط القراية.
        color: Color.alphaBlend(t.card, t.bgTop),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: t.glassBorder),
      ),
      child: SingleChildScrollView(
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
                  child: Text(
                    allOk ? 'كل الصلاحيات مفتوحة' : 'صلاحيات الأذان',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: t.text,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              allOk
                  ? 'مفيش حاجة ناقصة. لو الإشعار مش ظاهر برضه، شوف «إعدادات إشعارات التطبيق» تحت.'
                  : 'اضغط على أي سطر مقفول عشان تفتحه من النظام.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.7),
            ),
            const SizedBox(height: 14),
            for (final r in rows) ...[
              GestureDetector(
                onTap: r.ok ? null : () => Navigator.of(context).pop(r.act),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                  decoration: BoxDecoration(
                    color: r.ok ? t.gold.withValues(alpha: 0.07) : t.bgTop,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: r.ok
                          ? t.gold.withValues(alpha: 0.35)
                          : t.glassBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: r.ok ? t.gold : Colors.transparent,
                          border: Border.all(color: r.ok ? t.gold : t.muted),
                        ),
                        child: r.ok
                            ? AppIcon(
                                'check',
                                size: 14,
                                color: t.bgTop.computeLuminance() > 0.6
                                    ? Colors.black
                                    : Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.title,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: t.text,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              r.body,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: t.muted,
                                fontSize: 12,
                                height: 1.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!r.ok) ...[
                        const SizedBox(width: 8),
                        Text(
                          'افتح',
                          style: TextStyle(
                            color: t.gold,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => Navigator.of(context).pop('sysNotif'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.gold,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Text(
                  'إعدادات إشعارات التطبيق',
                  style: TextStyle(
                    color: t.bgTop,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => Navigator.of(context).pop('sysApp'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                alignment: Alignment.center,
                child: Text(
                  'إعدادات التطبيق في النظام',
                  style: TextStyle(color: t.muted, fontSize: 13.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for each thing the adhan needs, one at a time and only when it is actually missing:
/// a reason sheet first, then the one system dialog it belongs to.
Future<void> showPermissionWizard(BuildContext context, AppTheme t) async {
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
                child: Text(
                  title,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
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
              decoration: BoxDecoration(
                color: t.gold,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Text(
                cta,
                style: TextStyle(
                  color: t.bgTop,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => Navigator.of(c).pop(false),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              alignment: Alignment.center,
              child: Text(
                'مش دلوقتي، ممكن من الإعدادات',
                style: TextStyle(color: t.muted, fontSize: 13.5),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  return ok == true;
}
