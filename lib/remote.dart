import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'clock.dart';
import 'icons.dart';
import 'net.dart';
import 'theme.dart';

/// رسائل بصيرة: ملف إعدادات منشور على الويب، والتطبيق بيقراه ويحفظه.
/// مفيش سيرفر ومفيش حساب — الملف نفسه هو قناة الرسائل.
///
/// اللي بيتقرا منه: `welcome` (بوب أب أول فتح) و`announcements` (رسايل).
/// `update` مش بيتقرا هنا خالص: الرقم اللي جواه بيخص نسخة تانية، ولو اتقرا
/// التطبيق هيطلب من الناس ينزّلوا نسخة قديمة.
const remoteConfigUrl = 'https://baseera-config.vercel.app/config.json';

class RemoteWelcome {
  final String id;
  final String title;
  final String body;
  final String button;
  const RemoteWelcome(this.id, this.title, this.body, this.button);
}

class RemoteNote {
  final String id;
  final String title;
  final String body;
  const RemoteNote(this.id, this.title, this.body);
}

class Remote {
  static Map<String, dynamic>? _cfg;
  static const _key = 'remote-config';
  static const _atKey = 'remote-config-at';
  static const _seenWelcome = 'remote-welcome-seen';
  static const _seenNotes = 'remote-notes-seen';

  static Map<String, dynamic>? get cfg => _cfg;

  /// رسالة الترحيب الافتراضية: مكتوبة جوه التطبيق، فهي بتظهر من أول فتح
  /// حتى لو مفيش نت خالص. نفس نص الرسالة المنشورة، عشان لما النت يشتغل
  /// مايحصلش تغيير مفاجئ.
  static const defaultWelcome = RemoteWelcome(
    'w1',
    'أهلاً بك في بصيرة',
    'رفيقك اليومي للصلاة والقرآن والأذكار. أوقات الصلاة والأذان والمصحف '
        'تعمل بالكامل بدون إنترنت. نسأل الله أن ينفعك به.',
    'ابدأ',
  );

  /// إعلان افتراضي واحد، بنصه هو اللي في لوحة التحكم — مش نص مخترع.
  static const defaultNotes = <RemoteNote>[
    RemoteNote('n-default', 'بصيرة', 'مجاني تمام بدون اي اعلانات'),
  ];

  /// بيقرا آخر نسخة محفوظة من الملف. سريع، ومحتاجش نت — بيتنادى قبل
  /// ما نعرض أي رسالة، فالرسالة اللي الشخص شافها آخر مرة هي اللي تظهر.
  static Future<void> loadCache() async {
    if (_cfg != null) return;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw == null) return;
      final j = jsonDecode(raw);
      if (j is Map<String, dynamic>) _cfg = j;
    } catch (_) {}
  }

  /// بيحدّث الملف من النت لو عدّى ٦ ساعات. لو النت مقطوع بيسيب آخر نسخة
  /// محفوظة زي ما هي، فالإعلان اللي اتنشر قبل كده بيفضل شغال أوف لاين.
  static Future<void> refresh({bool force = false}) async {
    try {
      await loadCache();
      final p = await SharedPreferences.getInstance();
      if (!force) {
        final at = p.getInt(_atKey) ?? 0;
        final age = clockNow().millisecondsSinceEpoch - at;
        if (_cfg != null && age < 6 * 60 * 60 * 1000) return;
      }
      final r = await getWithRetry(
        Uri.parse(remoteConfigUrl),
        timeout: const Duration(seconds: 8),
        tries: 2,
      );
      if (r == null || r.statusCode != 200) return;
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      if (j is! Map<String, dynamic>) return;
      _cfg = j;
      await p.setString(_key, jsonEncode(j));
      await p.setInt(_atKey, clockNow().millisecondsSinceEpoch);
    } catch (_) {}
  }

  static RemoteWelcome? welcome() {
    final w = _cfg?['welcome'];
    // مفيش نسخة محفوظة ولا نت: بنعرض الترحيب اللي جوه التطبيق.
    if (w is! Map) return defaultWelcome;
    final title = '${w['title'] ?? ''}'.trim();
    final body = '${w['body'] ?? ''}'.trim();
    if (title.isEmpty && body.isEmpty) return null;
    final btn = '${w['button'] ?? ''}'.trim();
    return RemoteWelcome(
      '${w['id'] ?? 'w1'}',
      title,
      body,
      btn.isEmpty ? 'تمام' : btn,
    );
  }

  static List<RemoteNote> notes() {
    final a = _cfg?['announcements'];
    if (a is! List) return defaultNotes;
    final out = <RemoteNote>[];
    for (final e in a) {
      if (e is! Map) continue;
      if (e['on'] == false) continue;
      final title = '${e['title'] ?? ''}'.trim();
      final body = '${e['body'] ?? e['text'] ?? ''}'.trim();
      if (title.isEmpty && body.isEmpty) continue;
      out.add(RemoteNote('${e['id'] ?? title}', title, body));
    }
    return out;
  }

  /// آخر رسالة لسه الشخص ما شافهاش (أو null).
  static Future<RemoteNote?> unseenNote() async {
    try {
      final p = await SharedPreferences.getInstance();
      final seen = (p.getStringList(_seenNotes) ?? const <String>[]).toSet();
      for (final n in notes()) {
        if (!seen.contains(n.id)) return n;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> markNoteSeen(String id) async {
    try {
      final p = await SharedPreferences.getInstance();
      final seen = (p.getStringList(_seenNotes) ?? const <String>[]).toSet();
      seen.add(id);
      await p.setStringList(_seenNotes, seen.toList());
    } catch (_) {}
  }

  /// إعلان جديد: بيظهر مرة واحدة لكل إعلان، زي الترحيب بالظبط.
  static Future<void> maybeShowNote(BuildContext context, AppTheme t) async {
    final n = await unseenNote();
    if (n == null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: t.gold.withValues(alpha: 0.3)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AppIcon('bell', size: 16, color: t.gold),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        n.title.isEmpty ? 'رسالة من بصيرة' : n.title,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: t.text,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (n.body.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    n.body,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: t.muted, fontSize: 13, height: 1.8),
                  ),
                ],
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.gold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: t.gold.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'تمام',
                      style: TextStyle(
                        color: t.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await markNoteSeen(n.id);
  }

  /// بوب أب أول فتح: بيظهر مرة واحدة لكل نسخة من رسالة الترحيب.
  static Future<void> maybeShowWelcome(BuildContext context, AppTheme t) async {
    final w = welcome();
    if (w == null || !context.mounted) return;
    String? seen;
    try {
      final p = await SharedPreferences.getInstance();
      seen = p.getString(_seenWelcome);
    } catch (_) {}
    if (seen == w.id) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: t.gold.withValues(alpha: 0.35)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.gold.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: AppIcon('mosque', size: 24, color: t.gold),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  w.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
                if (w.body.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    w.body,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: t.muted,
                      fontSize: 13.5,
                      height: 1.8,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.gold,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      w.button,
                      style: const TextStyle(
                        color: Color(0xFF0A0D11),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_seenWelcome, w.id);
    } catch (_) {}
  }
}
