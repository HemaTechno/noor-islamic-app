import 'package:flutter/material.dart';

import '../audio.dart';
import '../backup.dart';
import '../icons.dart';
import '../motion.dart';
import '../notifications.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class SettingsScreen extends StatefulWidget {
  final AppTheme t;
  final VoidCallback onThemeChanged;
  final VoidCallback onRelocate;
  final double lat;
  final double lon;
  const SettingsScreen({
    super.key,
    required this.t,
    required this.onThemeChanged,
    required this.onRelocate,
    required this.lat,
    required this.lon,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _save({bool reschedule = true}) async {
    await Store.saveSettings();
    setState(() {});
    if (reschedule) await Notify.reschedule(Store.settings, widget.lat, widget.lon);
  }

  Future<void> _pickMethod(AppTheme t) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: t.bgMid,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: t.glassBorder),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text('طريقة الحساب',
                        style: TextStyle(color: t.muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ),
                ),
                for (final m in methods)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.pop(ctx, m.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              m.value,
                              style: TextStyle(
                                color: m.key == Store.settings.method ? t.text : t.muted,
                                fontSize: 13.5,
                                fontWeight: m.key == Store.settings.method ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (m.key == Store.settings.method)
                            AppIcon('check', size: 15, color: t.primary),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() => Store.settings.method = chosen);
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final s = Store.settings;
    return ListView(
      padding: const EdgeInsets.fromLTRB(ds.pad, 8, ds.pad, ds.pad),
      children: [
        Text('الإعدادات', style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w800, height: 1.3)),
        const SizedBox(height: ds.gap),
        _head(t, 'الشكل'),
        Glass(
          t: t,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final th in themes)
                GestureDetector(
                  onTap: () {
                    setState(() => Store.settings.theme = th.id);
                    Store.saveSettings();
                    widget.onThemeChanged();
                  },
                  child: Container(
                    width: 62,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: Color.alphaBlend(th.primary.withValues(alpha: 0.07), t.bgMid),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: th.id == s.theme ? t.gold : t.glassBorder,
                        width: th.id == s.theme ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: th.primary.withValues(alpha: 0.22),
                            border: Border.all(color: th.primary, width: 1.6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(th.name,
                            style: TextStyle(
                                color: t.text.withValues(alpha: th.id == s.theme ? 0.95 : 0.7),
                                fontSize: 10,
                                fontWeight: th.id == s.theme ? FontWeight.w700 : FontWeight.w500)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: ds.gap),
        _head(t, 'المواقيت'),
        Glass(
          t: t,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('طريقة الحساب', style: TextStyle(color: t.muted, fontSize: 12)),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => _pickMethod(t),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          methods.firstWhere((m) => m.key == s.method, orElse: () => methods.first).value,
                          style: TextStyle(color: t.text, fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                      AppIcon('chevL', size: 14, color: t.muted),
                    ],
                  ),
                ),
              ),
              Divider(color: t.glassBorder, height: 20),
              Text('المذهب في العصر', style: TextStyle(color: t.muted, fontSize: 12)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final m in [('shafi', 'الشافعي'), ('hanafi', 'الحنفي')])
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() => Store.settings.madhab = m.$1);
                          _save();
                        },
                        child: Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: s.madhab == m.$1 ? t.primary.withValues(alpha: 0.22) : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: s.madhab == m.$1 ? t.primary : t.glassBorder),
                          ),
                          child: Text(m.$2,
                              style: TextStyle(
                                color: s.madhab == m.$1 ? t.text : t.muted,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              )),
                        ),
                      ),
                    ),
                ],
              ),
              Divider(color: t.glassBorder, height: 22),
              Row(
                children: [
                  Expanded(child: Text('تنبيه قبل الصلاة', style: TextStyle(color: t.text, fontSize: 14))),
                  IconButton(
                    onPressed: () {
                      if (s.preMin <= 0) return;
                      setState(() => Store.settings.preMin = s.preMin >= 30 ? 0 : s.preMin + 5);
                      _save();
                    },
                    icon: AppIcon('minus', size: 16, color: t.muted),
                  ),
                  Text(s.preMin == 0 ? 'مقفول' : '${ar('${s.preMin}')} د',
                      style: TextStyle(color: t.gold, fontSize: 14, fontWeight: FontWeight.w700)),
                  IconButton(
                    onPressed: () {
                      if (s.preMin >= 30) return;
                      setState(() => Store.settings.preMin = s.preMin == 0 ? 5 : s.preMin + 5);
                      _save();
                    },
                    icon: AppIcon('plus', size: 16, color: t.muted),
                  ),
                ],
              ),
              Divider(color: t.glassBorder, height: 20),
              Row(
                children: [
                  Expanded(child: Text('الأذان والتنبيهات', style: TextStyle(color: t.text, fontSize: 14))),
                  Switch(
                    value: s.alertsOn,
                    activeThumbColor: t.primary,
                    onChanged: (v) {
                      setState(() => Store.settings.alertsOn = v);
                      _save();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: ds.gap),
        _head(t, 'صوت الأذان'),
        Glass(
          t: t,
          child: Column(
            children: [
              for (final e in Audio.adhanSounds.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: s.adhanSound == e.key ? t.primary : Colors.transparent,
                          border: Border.all(
                            color: s.adhanSound == e.key ? t.primary : t.text.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Center(child: StrokeCheck(size: 13, color: Colors.white, value: s.adhanSound == e.key)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            setState(() => Store.settings.adhanSound = e.key);
                            _save();
                          },
                          child: Text(e.value, style: TextStyle(color: t.text, fontSize: 14)),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Audio.playAdhan(e.key),
                        icon: AppIcon('volume', size: 19, color: t.gold),
                      ),
                    ],
                  ),
                ),
              Divider(color: t.glassBorder, height: 16),
              Row(
                children: [
                  Expanded(child: Text('تجربة صوت الإقامة', style: TextStyle(color: t.text, fontSize: 13))),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Audio.playIqama(),
                    icon: AppIcon('volume', size: 19, color: t.gold),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: ds.gap),
        _head(t, 'الموقع'),
        Glass(
          t: t,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${s.lat?.toStringAsFixed(4) ?? '—'}, ${s.lon?.toStringAsFixed(4) ?? '—'}',
                style: TextStyle(color: t.text, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text('المواقيت بتتحسب على الجهاز من غير نت.',
                  style: TextStyle(color: t.muted, fontSize: 11)),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: widget.onRelocate,
                icon: AppIcon('location', size: 15, color: t.primary),
                label: Text('تحديث الموقع', style: TextStyle(color: t.primary, fontSize: 13)),
                style: OutlinedButton.styleFrom(side: BorderSide(color: t.glassBorder)),
              ),
            ],
          ),
        ),
        const SizedBox(height: ds.gap),
        _head(t, 'النسخ الاحتياطي'),
        Glass(
          t: t,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('نسخة صغيرة فيها الإعدادات والورد وسجل الصلوات.',
                  style: TextStyle(color: t.muted, fontSize: 11, height: 1.7)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          await Backup.share();
                        } catch (_) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('مش قادر أعمل النسخة', style: TextStyle(color: t.text))),
                          );
                        }
                      },
                      icon: AppIcon('share', size: 15, color: t.primary),
                      label: Text('تصدير', style: TextStyle(color: t.primary, fontSize: 13)),
                      style: OutlinedButton.styleFrom(side: BorderSide(color: t.glassBorder)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final n = await Backup.pickAndRestore();
                          if (!mounted || n < 0) return;
                          setState(() {});
                          widget.onThemeChanged();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('تم استرجاع النسخة', style: TextStyle(color: t.text))),
                          );
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('الملف مش نسخة من بصيرة', style: TextStyle(color: t.text))),
                          );
                        }
                      },
                      icon: AppIcon('download', size: 15, color: t.gold),
                      label: Text('استرجاع', style: TextStyle(color: t.gold, fontSize: 13)),
                      style: OutlinedButton.styleFrom(side: BorderSide(color: t.glassBorder)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: ds.gap),
        _head(t, 'عن التطبيق'),
        Glass(
          t: t,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('بصيرة', style: TextStyle(color: t.text, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('نسخة فلاتر تجريبية ٠.١ — بتشتغل أوفلاين بالكامل.',
                  style: TextStyle(color: t.muted, fontSize: 11, height: 1.7)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _head(AppTheme t, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8, right: 4),
        child: Text(text, style: TextStyle(color: t.gold, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
      );
}
