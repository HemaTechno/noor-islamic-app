import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../card_share.dart';
import '../design.dart';
import '../icons.dart';
import '../settings.dart';
import '../streak.dart';
import '../streak_card.dart';
import '../ayah_audio.dart';
import '../ayah_of_day.dart';
import '../clip.dart';
import '../theme.dart';
import '../widgets.dart';
import 'package:hijri/hijri_calendar.dart';
import '../util.dart' show ar;

const _hijriMonths = [
  'محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة',
  'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة',
];

String _dateLine(DateTime now) {
  try {
    final h = HijriCalendar.fromDate(now);
    final m = _hijriMonths[(h.hMonth - 1).clamp(0, 11)];
    return '${ar('${h.hDay}')} $m ${ar('${h.hYear}')} هـ';
  } catch (_) {
    return '';
  }
}

/// الاستريك: كام يوم ورا بعض، كارت يتشارك، وصحابك بمقارنة بسيطة.
///
/// الصحاب مش مزامنة لايف: كل واحد بياخد كود من التطبيق ويديه للتاني، والتطبيق
/// بيقرا الكود ويعرض أرقامه. مفيش سيرفر ومفيش حساب، فمفيش حاجة بتطلع من الجهاز.
class StreakView extends StatefulWidget {
  final AppTheme t;
  const StreakView({super.key, required this.t});

  @override
  State<StreakView> createState() => _StreakViewState();
}

class _StreakViewState extends State<StreakView> {
  final GlobalKey _cardKey = GlobalKey();
  Streak? _s;
  final List<String> _friends = [];
  bool _busyClip = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final done = await readPrayed();
    final s = computeStreak(done, DateTime.now());
    if (mounted) setState(() => _s = s);
  }

  Future<void> _share() async {
    HapticFeedback.selectionClick();
    final s = _s;
    if (s == null) return;
    try {
      final bytes = await captureCard(_cardKey, const Color(0xFF080B0E), pixelRatio: 3.2);
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/basera-streak.png');
      await f.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(f.path, mimeType: 'image/png')],
        text: 'استريكي في بصيرة: ${s.current} يوم متواصل',
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
          content: Text('المشاركة ما اشتغلتش على الجهاز ده', textAlign: TextAlign.right),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Future<void> _clip() async {
    HapticFeedback.selectionClick();
    final a = ayahOfDay(DateTime.now());
    setState(() => _busyClip = true);
    final path = await ClipMaker.build(
      cardKey: _cardKey,
      audioUrl: AyahAudio.urlFor(AyahAudio.fallback, a.surah, a.ayah),
    );
    if (!mounted) return;
    setState(() => _busyClip = false);
    if (path == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
        content: Text('المقطع ما اتعملش. جرّب تاني على واي فاي.', textAlign: TextAlign.right),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    await SharePlus.instance.share(ShareParams(
      files: [XFile(path, mimeType: 'video/mp4')],
      text: 'استريكي في بصيرة: ${_s?.current ?? 0} يوم متواصل',
    ));
  }

  Future<void> _addFriend() async {
    final nameCtl = TextEditingController();
    final codeCtl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.t.card,
        title: Text('ضيف صاحب', textAlign: TextAlign.right, style: TextStyle(color: widget.t.text)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtl,
              textAlign: TextAlign.right,
              style: TextStyle(color: widget.t.text),
              decoration: const InputDecoration(labelText: 'الاسم'),
            ),
            TextField(
              controller: codeCtl,
              textAlign: TextAlign.right,
              style: TextStyle(color: widget.t.text),
              decoration: const InputDecoration(labelText: 'الكود (BSR-12-20)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ضيف')),
        ],
      ),
    );
    if (ok != true) return;
    final parsed = parseStreakCode(codeCtl.text);
    if (parsed == null) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
          content: Text('الكود مش مظبوط. لازم يبقى شكله BSR-12-20', textAlign: TextAlign.right),
          behavior: SnackBarBehavior.floating,
        ));
      }
      return;
    }
    setState(() => _friends.add('${nameCtl.text.trim().isEmpty ? 'صاحب' : nameCtl.text.trim()}|$parsed'));
    final st = SettingsStore.current;
    st.streakFriends = List<String>.from(_friends);
    SettingsStore.save();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final s = _s;
    final st = SettingsStore.current;
    if (st.streakFriends.isNotEmpty && _friends.isEmpty) {
      _friends.addAll(st.streakFriends);
    }
    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 150),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s == null)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            Glass(
              t: t,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${s.current} يوم متواصل',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: t.gold,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'أطول سلسلة: ${s.best} يوم',
                              textAlign: TextAlign.right,
                              style: TextStyle(color: t.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 92,
                        height: 92,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 92,
                              height: 92,
                              child: CircularProgressIndicator(
                                value: (s.today / 5).clamp(0.0, 1.0),
                                strokeWidth: 8,
                                backgroundColor: Colors.white.withValues(alpha: 0.10),
                                valueColor: AlwaysStoppedAnimation(t.gold),
                              ),
                            ),
                            Text(
                              '${s.today}/5',
                              style: TextStyle(
                                fontFamily: 'SairaCondensed',
                                fontSize: 30,
                                color: t.gold,
                                height: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  WaveDivider(height: 14, opacity: 0.9),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i < 7; i++)
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: s.week[i] ? t.gold : Colors.white.withValues(alpha: 0.08),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'][i],
                            style: TextStyle(
                              fontSize: 12,
                              color: s.week[i] ? const Color(0xFF0A0D11) : t.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: _share,
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  color: t.gold,
                  borderRadius: BorderRadius.circular(Bs.rCard),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'شارك الكارت',
                  style: TextStyle(
                    color: Color(0xFF0A0D11),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _clip,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(Bs.rCard),
                  border: Border.all(color: t.gold.withValues(alpha: 0.45)),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_busyClip)
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: t.gold),
                      )
                    else
                      AppIcon('play', size: 16, color: t.gold),
                    const SizedBox(width: 8),
                    Text(_busyClip ? 'بيتعمل…' : 'مقطع ١٥ ثانية',
                        style: TextStyle(color: t.gold, fontSize: 14, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'مقطع عمودي ١٠٨٠×١٩٢٠ بصوت آية اليوم — جاهز للريل من غير مونتاج.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
            ),
            const SizedBox(height: 8),
            Text(
              'بيفتح مشاركة الجهاز: إنستجرام، تيك توك، واتساب… الكارت ٩:١٦ جاهز للستوري.',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6),
            ),
            const SizedBox(height: 18),
            SectionHead(
              title: 'صحابك',
              t: t,
              action: GestureDetector(
                onTap: _addFriend,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: t.gold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(Bs.rPill),
                    border: Border.all(color: t.gold.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      AppIcon('plus', size: 14, color: t.gold),
                      const SizedBox(width: 6),
                      Text('ضيف صاحب', style: TextStyle(color: t.gold, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),
            if (_friends.isEmpty)
              Glass(
                t: t,
                padding: const EdgeInsets.all(14),
                child: Text(
                  'لسه مفيش صحاب. ابعتله كودك (${streakCode(s)}) وهو يبعتهولك، وتضيفه هنا — '
                  'مفيش حساب ولا سيرفر، الأرقام بتتنقل بينكم إنتو.',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.muted, fontSize: 12, height: 1.7),
                ),
              )
            else
              for (final f in _friends)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Glass(
                    t: t,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: t.primary.withValues(alpha: 0.20),
                          ),
                          alignment: Alignment.center,
                          child: AppIcon('user', size: 16, color: t.primary),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            f.split('|').first,
                            textAlign: TextAlign.right,
                            style: TextStyle(color: t.text, fontSize: 14),
                          ),
                        ),
                        Text(
                          '${f.split('|').last.split('-').first} يوم',
                          style: TextStyle(
                            fontFamily: 'SairaCondensed',
                            fontSize: 18,
                            color: t.gold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 16),
            Text(
              'كودك: ${streakCode(s)}',
              textAlign: TextAlign.right,
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            const SizedBox(height: 24),
            SectionHead(title: 'الكارت اللي بيتشارك', t: t),
            Center(
              child: RepaintBoundary(
                key: _cardKey,
                child: StreakCard(t: t, s: s, dateLine: _dateLine(DateTime.now())),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
