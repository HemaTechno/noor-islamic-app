import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'icons.dart';
import 'theme.dart';

/// أربع معالجات مختلفة لكارت التلاوة مع صورة القارئ. كل واحدة بتحط الصورة في مكان
/// مختلف وبتحجز لها مساحة مختلفة، والوش بيبان كامل في الأربعة.
///
/// الصورة بتوصل من برّه (`photo`) عشان الشاشة تستخدم `Image.asset` العادي، والاختبار
/// يرسم نفس الصورة مفكوكة الترميز — التخطيط واحد في الحالتين.
enum TilawaCardStyle {
  /// شريط صورة عريض فوق الكلام.
  banner,

  /// صورة كبيرة مستطيلة جنب الكلام.
  portrait,

  /// الصورة خلفية باهتة ورا الكلام (اللي في التطبيق دلوقتي).
  backdrop,

  /// صورة دايرة صغيرة في سطر العنوان، والكلام لوحده.
  round,
}

class TilawaCard extends StatelessWidget {
  const TilawaCard({
    super.key,
    required this.t,
    required this.style,
    this.photo,
    this.title = 'تلاوة القرآن',
    this.surah = 'سورة الكهف',
    this.reciter = 'مشاري راشد العفاسي',
    this.onVoice,
    this.onAll,
    this.onFav,
    this.onlyFav = false,
    this.sleepLabel = 'مؤقت النوم',
  });

  final AppTheme t;
  final TilawaCardStyle style;
  final Widget? photo;
  final String title;
  final String surah;
  final String reciter;
  final VoidCallback? onVoice;
  final VoidCallback? onAll;
  final VoidCallback? onFav;
  final bool onlyFav;
  final String sleepLabel;

  @override
  Widget build(BuildContext context) {
    final body = switch (style) {
      TilawaCardStyle.banner => _banner(),
      TilawaCardStyle.portrait => _portrait(),
      TilawaCardStyle.backdrop => _backdrop(),
      TilawaCardStyle.round => _round(),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          color: Color.alphaBlend(t.card, t.bgTop),
          border: Border.all(color: t.glassBorder),
          borderRadius: BorderRadius.circular(26),
        ),
        child: body,
      ),
    );
  }

  // ——— ١. شريط صورة فوق الكلام ———
  Widget _banner() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 150, child: _photoPanel()),
        Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 14), child: _text(t)),
      ],
    );
  }

  /// لوحة الصورة: بتتحط على أول الكارت (يمين في RTL) بارتفاع المساحة، والوش كامل لأن
  /// الصورة بتتقصّ من الجناب مش من فوق، وبتدوب في لون الكارت بتدرّج بدل حافة مستقيمة.
  Widget _photoPanel({bool fullWidth = false}) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          left: fullWidth ? 0 : null,
          width: fullWidth ? null : 190,
          child: ClipRect(
            child: Align(
              alignment: Alignment.centerRight,
              widthFactor: 1,
              child: SizedBox.expand(child: photo ?? _photoFallback()),
            ),
          ),
        ),
        // تدرّج أفقي: الصورة بتظهر من ٤٥٪ ناحية اليمين وتدوب في لون الكارت على الشمال،
        // وتدرّج رأسي تحت عشان الحافة السفلية للصورة ماتبقاش خط مستقيم.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color.alphaBlend(t.card, t.bgTop),
                  Color.alphaBlend(t.card, t.bgTop),
                  Color.alphaBlend(t.card, t.bgTop).withValues(alpha: 0.92),
                  Color.alphaBlend(t.card, t.bgTop).withValues(alpha: 0.0),
                ],
                stops: fullWidth
                    ? const [0.0, 0.30, 0.55, 0.95]
                    : const [0.0, 0.28, 0.46, 0.98],
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 46,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(t.card, t.bgTop).withValues(alpha: 0.0),
                  Color.alphaBlend(t.card, t.bgTop),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ——— ٢. صورة كبيرة جنب الكلام ———
  Widget _portrait() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // في RTL الأول = يمين، والكلام بيفضل على الشمال.
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(width: 108, height: 132, child: photo ?? _photoFallback()),
          ),
          const SizedBox(width: 12),
          Expanded(child: _text(t, compact: true)),
        ],
      ),
    );
  }

  // ——— ٣. الصورة خلفية باهتة ورا الكلام ———
  Widget _backdrop() {
    final base = Color.alphaBlend(t.card, t.bgTop);
    // ارتفاع محدّد: من غيره الـStack بياخد طول الشاشة كلها والكارت يتمدد.
    return SizedBox(
      height: 214,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // الصورة ورا الكارت بالكامل، مموّهة عشان تبقى خلفية مش صورة، والنص يفضل مقروء.
          ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 4.5, sigmaY: 4.5),
              child: SizedBox.expand(child: photo ?? _photoFallback()),
            ),
          ),
          // تعتيم قوي: النص لازم يفضل مقروء فوق الصورة.
          const DecoratedBox(decoration: BoxDecoration(color: Color(0x4D000000))),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  base.withValues(alpha: 0.02),
                  base.withValues(alpha: 0.30),
                  base.withValues(alpha: 0.94),
                  base.withValues(alpha: 0.99),
                ],
                stops: const [0.0, 0.38, 0.62, 0.95],
              ),
            ),
          ),
          Padding(padding: const EdgeInsets.all(14), child: _text(t)),
        ],
      ),
    );
  }

  // ——— ٤. صورة دايرة صغيرة ———
  Widget _round() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipOval(
                child: SizedBox(width: 52, height: 52, child: photo ?? _photoFallback()),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(title,
                        style: TextStyle(color: t.muted, fontSize: 12), textAlign: TextAlign.right),
                    const SizedBox(height: 2),
                    Text(surah,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: t.text, fontSize: 20, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _reciterRow(),
          const SizedBox(height: 10),
          _chips(),
          const SizedBox(height: 10),
          _sleepRow(),
        ],
      ),
    );
  }

  Widget _photoFallback() => ColoredBox(
        color: t.glass,
        child: Center(child: AppIcon('user', size: 22, color: t.muted)),
      );

  /// جسم الكارت المشترك: العنوان، اسم السورة، والقارئ وزرار «قول».
  Widget _text(AppTheme t, {bool compact = false}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: TextStyle(color: t.muted, fontSize: 12), textAlign: TextAlign.right),
        const SizedBox(height: 4),
        Text(surah,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        _reciterRow(),
        const SizedBox(height: 10),
        _chips(),
        const SizedBox(height: 10),
        _sleepRow(),
      ],
    );
  }

  Widget _reciterRow() {
    return Row(
      children: [
        // الزرار الأول في RTL = أقصى اليمين، بعيد عن الصورة اللي على الشمال/فوق.
        GestureDetector(
          onTap: onVoice,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: t.gold.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: t.gold.withValues(alpha: 0.45)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon('mic', size: 14, color: t.gold),
                const SizedBox(width: 5),
                Text('قول',
                    style:
                        TextStyle(color: t.gold, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(reciter,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(color: t.gold, fontSize: 13.5)),
        ),
      ],
    );
  }

  Widget _chips() {
    Widget chip(String label, bool on, VoidCallback? tap) => GestureDetector(
          onTap: tap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: on ? t.gold.withValues(alpha: 0.16) : t.glass,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: on ? t.gold.withValues(alpha: 0.55) : t.glassBorder),
            ),
            child: Text(label,
                style: TextStyle(
                    color: on ? t.gold : t.text,
                    fontSize: 13,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
          ),
        );
    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.end,
        children: [
          chip('المفضلة', onlyFav, onFav),
          chip('كل السور', !onlyFav, onAll),
        ],
      ),
    );
  }

  Widget _sleepRow() {
    Widget step(String m) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: t.glass,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: t.glassBorder),
          ),
          child: Text(m, style: TextStyle(color: t.text, fontSize: 12)),
        );
    return Row(
      children: [
        Expanded(
          child: Text(sleepLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12.5)),
        ),
        const SizedBox(width: 6),
        AppIcon('clock', size: 14, color: t.muted),
        const SizedBox(width: 8),
        for (final m in const ['٦٠', '٣٠', '١٥']) ...[
          step(m),
          const SizedBox(width: 6),
        ],
      ],
    );
  }
}
