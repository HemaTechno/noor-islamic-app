import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../icons.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';

const guideSeenKey = 'guide-seen';

Future<bool> guideSeen() async {
  final sp = await SharedPreferences.getInstance();
  return sp.getBool(guideSeenKey) ?? false;
}

Future<void> setGuideSeen() async {
  final sp = await SharedPreferences.getInstance();
  await sp.setBool(guideSeenKey, true);
}

/// «مرشد بصيرة» — the same seven steps, word for word, one card at a time.
class GuideScreen extends StatefulWidget {
  final AppTheme t;
  final VoidCallback onDone;
  const GuideScreen({super.key, required this.t, required this.onDone});

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _Step {
  final String icon;
  final String title;
  final String body;
  const _Step(this.icon, this.title, this.body);
}

const _steps = <_Step>[
  _Step(
    'mosque',
    'المواقيت والأذان',
    'أول تبويب فيه الصلاة القادمة والعد التنازلي ليها، محسوبة على مكانك. الأذان بيشتغل لوحده حتى لو التطبيق مقفول، بشرط إن صلاحيات الإشعارات والخلفية والمنبّهات الدقيقة تكون مفتوحة. تقدر تختار صوت الأذان من الإعدادات وتجرّبه قبل ما تعتمد عليه.',
  ),
  _Step(
    'book',
    'المصحف',
    'تبويب القرآن: تقرا، تسمع تلاوة، وتعمل ورد يومي بمقدار تحددّه لنفسك. فيه كمان الحفظ بالتسميع: تخفي النص وتقرا بصوتك والتطبيق يتابع الكلمات.',
  ),
  _Step(
    'heart',
    'الأذكار',
    'أذكار الصباح والمساء وأذكار اليوم كاملة مش مقطوعة، ومعاها عدّاد تسبيح. الأذكار شغالة بدون إنترنت.',
  ),
  _Step(
    'qibla',
    'القبلة والأدوات',
    'من تبويب «أدوات»: اتجاه القبلة، والسبحة، وأدوات صغيرة بتفيدك في يومك. القبلة محتاجة الموقع مفتوح.',
  ),
  _Step(
    'flame',
    'الورد اليومي والمجموعات',
    'تقدر تعمل مجموعة صغيرة من الأصحاب بكود بسيط. الورد اليومي بيتنقل بينكم بالدور، وكل واحد بيوصله إشعار في يومه، وفيه streak بيتكسر لو حد غاب. الكود بس هو اللي بيدخل الناس، وكل عضو بيفتح مجموعته بتوكنه.',
  ),
  _Step(
    'grid',
    'الودجت',
    'حط ودجت بصيرة على شاشة موبايلك: الصلاة القادمة، والورد، والأذكار. الودجت بيتحدّث لوحده مع المواقيت.',
  ),
  _Step(
    'lock',
    'الإعدادات والنسخة الاحتياطية',
    'من الإعدادات: الأذان والصوت، الثيم، الأيقونة، وحالة تشفير بياناتك على الجهاز. وأهم حاجة: اعمل نسخة احتياطية بباسكي من نفس الشاشة — لو حذفت التطبيق أو غيّرت موبايل، بترجع بياناتك بالباسكي ده.',
  ),
];

class _GuideScreenState extends State<GuideScreen> {
  int i = 0;

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final step = _steps[i];
    final last = i == _steps.length - 1;

    Future<void> finish() async {
      await setGuideSeen();
      widget.onDone();
    }

    return ListView(
      primary: false,
      padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 18, 20, 40),
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: finish,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                child: Text('تخطي',
                    style: TextStyle(
                        color: t.muted, fontSize: 13.5, decoration: TextDecoration.underline)),
              ),
            ),
            const Spacer(),
            Text('مرشد بصيرة', style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w700)),
          ],
        ),
        SizedBox(height: MediaQuery.sizeOf(context).height * 0.07),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var n = 0; n < _steps.length; n++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: n == i ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: n == i
                      ? t.gold
                      : n < i
                          ? t.gold.withValues(alpha: 0.47)
                          : t.glassBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Glass(
          t: t,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: t.gold.withValues(alpha: 0.09),
                  shape: BoxShape.circle,
                  border: Border.all(color: t.gold.withValues(alpha: 0.33)),
                ),
                child: Center(child: AppIcon(step.icon, size: 30, color: t.gold)),
              ),
              const SizedBox(height: 14),
              Text(step.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text(step.body,
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.muted, fontSize: 14.5, height: 1.79)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text('${ar(i + 1)} من ${ar(_steps.length)}',
            textAlign: TextAlign.center, style: TextStyle(color: t.muted, fontSize: 12)),
        const SizedBox(height: 16),
        GestureDetector(
          onTap: () => last ? finish() : setState(() => i++),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 15),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: t.gold, borderRadius: BorderRadius.circular(18)),
            child: Text(last ? 'خلصت، ودّيني للتطبيق' : 'التالي',
                style: TextStyle(color: t.bgTop, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ),
        if (i > 0)
          GestureDetector(
            onTap: () => setState(() => i--),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('السابق',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.muted, fontSize: 13.5, decoration: TextDecoration.underline)),
            ),
          ),
        const SizedBox(height: 10),
        Text('تقدر ترجع للمرشد في أي وقت من الإعدادات ← معلومات.',
            textAlign: TextAlign.center, style: TextStyle(color: t.muted, fontSize: 11, height: 1.63)),
      ],
    );
  }
}
