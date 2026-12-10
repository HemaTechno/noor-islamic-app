import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../icons.dart';
import '../theme.dart';

/// إطار واحد من الفيديو اللي بيتحفظ. نفس لغة المشغل الصغير اللي اتوافق عليه:
/// كلمات الآية في النص والكلمة اللي بتتقرأ بالذهبي، اسم السورة محفور باهت ورا الكلام،
/// القارئ فوق، وشريط التقدم والوقت المتبقي تحت.
///
/// الآية الطويلة مبتتقصّش: بيتعرض منها مقطع بحد أقصى سطرين، والمقطع بيتزحلق
/// مع الكلمة اللي بتتقرأ، فالآية كلها بتتقرأ بالترتيب على الفيديو.
class VideoFrame extends StatelessWidget {
  final AppTheme t;
  final String surahName;
  final String reciterName;
  final List<String> words;
  final int activeWord;
  final int ayahNumber;
  final int ayahCount;
  final double progress;
  /// الوقت اللي فات من الفيديو، بيكبر. الكليب بيتفرج عليه لوحده، فالسالب مش مفهوم فيه.
  final String elapsed;
  final bool showMark;

  /// وضع الشريط: نفس مقاسات المشغل الصغير، مش كلام كبير ماكل الكادر.
  final bool compact;

  /// النسخة الكاملة: بانر ورا، صورة القارئ، زرار التشغيل، وشريط تقدم واضح.
  final bool rich;

  /// صورة القارئ، لو فيه صورة مرخّصة له. من غيرها بتفضل دايرة بعلامة التطبيق.
  final String? avatarAsset;

  /// صورة البانر اللي ورا الكارت.
  final String bannerAsset;

  const VideoFrame({
    super.key,
    required this.t,
    required this.surahName,
    required this.reciterName,
    required this.words,
    required this.activeWord,
    required this.ayahNumber,
    required this.ayahCount,
    required this.progress,
    required this.elapsed,
    this.showMark = true,
    this.compact = false,
    this.rich = false,
    this.avatarAsset,
    this.bannerAsset = 'assets/banner_desert.jpg',
  });

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final scale = w / 1080.0;
    double s(double v) => v * scale;
    final bg = BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [t.bgTop, t.bgMid, t.bgBottom],
        stops: const [0, 0.55, 1],
      ),
    );
    if (compact && rich) {
      return DecoratedBox(
        decoration: bg,
        child: Stack(
          children: [
            // بانر بصورة طبيعية، متعتمة قوي عشان الآية تفضل هي الواضحة
            Positioned.fill(
              child: Image.asset(bannerAsset, fit: BoxFit.cover),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      t.bgTop.withValues(alpha: 0.55),
                      t.bgMid.withValues(alpha: 0.68),
                      t.bgBottom.withValues(alpha: 0.78),
                    ],
                  ),
                ),
              ),
            ),
            Center(child: _richBar(s)),
          ],
        ),
      );
    }
    if (compact) return DecoratedBox(decoration: bg, child: _bar(s));
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.bgTop, t.bgMid, t.bgBottom],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(s(96), s(150), s(96), s(120)),
            child: Column(
              children: [
                Text(surahName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: 'Amiri', fontWeight: FontWeight.w700, color: t.gold, fontSize: s(54), height: 1.5)),
                SizedBox(height: s(4)),
                Text(reciterName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: 'UI', color: t.muted, fontSize: s(28), height: 1.4)),
                Expanded(
                  child: Center(
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text.rich(
                        TextSpan(children: [
                          for (var i = 0; i < words.length; i++)
                            TextSpan(
                              text: '${words[i]} ',
                              style: i == activeWord
                                  ? TextStyle(
                                      color: t.gold,
                                      shadows: [
                                        Shadow(
                                            color: t.gold.withValues(alpha: 0.45),
                                            blurRadius: s(26))
                                      ],
                                    )
                                  : null,
                            ),
                        ]),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'AmiriQuran',
                          color: t.text,
                          fontSize: s(84),
                          height: 1.9,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: s(18)),
                ClipRRect(
                  borderRadius: BorderRadius.circular(s(4)),
                  child: Stack(
                    children: [
                      Container(height: s(7), color: t.text.withValues(alpha: 0.12)),
                      FractionallySizedBox(
                        widthFactor: progress.clamp(0.0, 1.0),
                        child: Container(height: s(7), color: t.gold),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: s(18)),
                Row(
                  children: [
                    Text('آية ${_ar(ayahNumber)} من ${_ar(ayahCount)}',
                        style: TextStyle(
                            fontFamily: 'UI', color: t.muted, fontSize: s(26))),
                    const Spacer(),
                    Text(_arStr(elapsed),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                            fontFamily: 'UI',
                            color: t.muted,
                            fontSize: s(26),
                            fontFeatures: const [ui.FontFeature.tabularFigures()])),
                  ],
                ),
                if (showMark) ...[
                  SizedBox(height: s(46)),
                  Opacity(
                    opacity: 0.42,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset('assets/logo_mark.png',
                            height: s(40), filterQuality: FilterQuality.high),
                        SizedBox(width: s(10)),
                        Text('بصيرة',
                            style: TextStyle(
                                fontFamily: 'UI', color: t.muted, fontSize: s(24))),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// النسخة الكاملة من الكارت: صورة القارئ، اسم السورة، زرار التشغيل، الآية كاملة،
  /// وشريط تقدم واضح بالوقت. مفيش صورة للقراء في التطبيق، فالمكان ده دايرة ذهبية
  /// فيها علامة التطبيق لحد ما تبقى فيه صور حقيقية.
  Widget _richBar(double Function(double) s) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: s(44)),
      padding: EdgeInsets.fromLTRB(s(28), s(26), s(28), s(26)),
      decoration: BoxDecoration(
        color: t.tabBg.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(s(44)),
        border: Border.all(color: t.gold.withValues(alpha: 0.35), width: s(2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: s(96),
                height: s(96),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.gold.withValues(alpha: 0.10),
                  border: Border.all(color: t.gold, width: s(3)),
                ),
                child: ClipOval(
                  child: avatarAsset == null
                      ? Center(
                          child: Image.asset('assets/logo_mark.png',
                              width: s(62), filterQuality: FilterQuality.high),
                        )
                      : Image.asset(avatarAsset!,
                          width: s(96), height: s(96), fit: BoxFit.cover),
                ),
              ),
              SizedBox(width: s(18)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(surahName,
                      style: TextStyle(
                          fontFamily: 'Amiri', fontWeight: FontWeight.w700, color: t.gold, fontSize: s(50), height: 1.3)),
                  SizedBox(height: s(2)),
                  Text(reciterName,
                      style: TextStyle(fontFamily: 'UI', color: t.muted, fontSize: s(24))),
                ],
              ),
              const Spacer(),
              Container(
                width: s(84),
                height: s(84),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.gold,
                  boxShadow: [
                    BoxShadow(
                        color: t.gold.withValues(alpha: 0.35),
                        blurRadius: s(24),
                        spreadRadius: s(2)),
                  ],
                ),
                child: Center(child: AppIcon('pause', size: s(30), color: t.bgTop)),
              ),
            ],
          ),
          SizedBox(height: s(24)),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              words.join(' '),
              textAlign: TextAlign.start,
              style: TextStyle(
                  fontFamily: 'AmiriQuran', color: t.gold, fontSize: s(42), height: 1.65),
            ),
          ),
          SizedBox(height: s(24)),
          Row(
            children: [
              Text(_arStr(elapsed),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontFamily: 'UI',
                      color: t.text,
                      fontSize: s(24),
                      fontFeatures: const [ui.FontFeature.tabularFigures()])),
              SizedBox(width: s(14)),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(s(6)),
                  child: Stack(
                    children: [
                      Container(height: s(10), color: t.text.withValues(alpha: 0.14)),
                      FractionallySizedBox(
                        widthFactor: progress.clamp(0.0, 1.0),
                        child: Container(height: s(10), color: t.gold),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: s(16)),
              Image.asset('assets/logo_mark.png', width: s(34), filterQuality: FilterQuality.high),
              SizedBox(width: s(8)),
              Text('بصيرة',
                  style: TextStyle(fontFamily: 'UI', color: t.muted, fontSize: s(22))),
            ],
          ),
        ],
      ),
    );
  }

  /// الشريط زي ما هو في التطبيق: اسم السورة والقارئ، الآية كاملة بمقاس صغير،
  /// شريط تقدم والوقت. الكلمة مش متلوّنة لوحدها: التلوين للآية كلها، لأن توقيت
  /// الكلمة الواحدة مش مقيس من التسجيل.
  Widget _bar(double Function(double) s) {
    return Center(
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: s(44)),
        padding: EdgeInsets.fromLTRB(s(26), s(22), s(26), s(24)),
        decoration: BoxDecoration(
          color: t.tabBg.withValues(alpha: 1),
          borderRadius: BorderRadius.circular(s(40)),
          border: Border.all(color: t.glassBorder, width: s(2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(surahName,
                    style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.w700, color: t.gold, fontSize: s(46))),
                SizedBox(width: s(14)),
                Text(reciterName,
                    style: TextStyle(fontFamily: 'UI', color: t.muted, fontSize: s(24))),
                const Spacer(),
                Text(_arStr(elapsed),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        fontFamily: 'UI',
                        color: t.muted,
                        fontSize: s(24),
                        fontFeatures: const [ui.FontFeature.tabularFigures()])),
              ],
            ),
            SizedBox(height: s(14)),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                words.join(' '),
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontFamily: 'AmiriQuran',
                  color: t.gold,
                  fontSize: s(40),
                  height: 1.6,
                ),
              ),
            ),
            SizedBox(height: s(18)),
            ClipRRect(
              borderRadius: BorderRadius.circular(s(4)),
              child: Stack(
                children: [
                  Container(height: s(7), color: t.text.withValues(alpha: 0.12)),
                  FractionallySizedBox(
                    widthFactor: progress.clamp(0.0, 1.0),
                    child: Container(height: s(7), color: t.gold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _d = '٠١٢٣٤٥٦٧٨٩';
  static String _arStr(String v) {
    final b = StringBuffer();
    for (final ch in v.split('')) {
      final i = '0123456789'.indexOf(ch);
      b.write(i >= 0 ? _d[i] : ch);
    }
    return b.toString();
  }

  static String _ar(int v) {
    final b = StringBuffer();
    for (final ch in '$v'.split('')) {
      final i = '0123456789'.indexOf(ch);
      b.write(i >= 0 ? _d[i] : ch);
    }
    return b.toString();
  }
}
