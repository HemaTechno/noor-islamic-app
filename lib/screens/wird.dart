import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../loading.dart';
import '../icons.dart';
import '../motion.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets.dart';
import '../wird.dart' as wd;
import '../clock.dart';

/// Seeded by the render tests only, so the group card can be looked at without a server.
wd.WardGroup? wirdTestGroup;

/// الورد اليومي — وردك الشخصي على الجهاز، ومعاه ورد المجموعة بالأكواد.
class WirdView extends StatefulWidget {
  final AppTheme t;
  const WirdView({super.key, required this.t});

  @override
  State<WirdView> createState() => _WirdViewState();
}

class _WirdViewState extends State<WirdView> {
  wd.Wird? _w;
  wd.WardGroup? _group;
  bool _busy = false;
  String _err = '';
  String _gType = 'khatma';
  int _gAmount = 1;
  int _gDays = 30;
  wd.GroupPreview? _preview;
  Timer? _pv;
  final _gName = TextEditingController(text: 'ورد العيلة');
  final _me = TextEditingController(text: 'أنا');
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    wd.loadWird().then((w) {
      if (!mounted) return;
      final seeded = wirdTestGroup;
      if (seeded != null) {
        w.group = (code: seeded.code, memberId: seeded.members.isEmpty ? 'm1' : seeded.members.first.id, name: seeded.name, lastSync: 0);
        setState(() {
          _w = w;
          _group = seeded;
        });
        return;
      }
      setState(() => _w = w);
      final g = w.group;
      if (g != null && g.memberId.isNotEmpty) _sync(g.code);
    });
    _code.addListener(_onCode);
  }

  @override
  void dispose() {
    _pv?.cancel();
    _gName.dispose();
    _me.dispose();
    _code.dispose();
    super.dispose();
  }

  // قبل الدخول: بيبان الهدف ونصيبك اليومي للكود اللي اتكتب، فمفيش رقم يفاجئ حد.
  void _onCode() {
    final c = wd.normalizeCode(_code.text);
    _pv?.cancel();
    if (!wd.isCode(c)) {
      if (_preview != null) setState(() => _preview = null);
      return;
    }
    _pv = Timer(const Duration(milliseconds: 400), () async {
      try {
        final p = await wd.previewGroup(c);
        if (mounted) setState(() => _preview = p);
      } catch (_) {
        if (mounted) setState(() => _preview = null);
      }
    });
  }

  Future<void> _sync(String code) async {
    final w = _w;
    final g = w?.group;
    if (w == null || g == null) return;
    try {
      final pushed = await wd.flushPending(w);
      if (pushed != w) setState(() => _w = pushed);
      final grp = await wd.fetchGroup(code, g.memberId);
      // النصيب بيتثبت من السيرفر؛ بنحفظه لكل يوم فالورد الشخصي بيتحاسب على اللي اتطلب منه
      // في اليوم ده، مش على رقم اتغيّر بعدين.
      if (grp.goal != null && grp.share != null) pushed.goals[wd.todayKey()] = grp.share!;
      pushed.group = (code: g.code, memberId: g.memberId, name: g.name, lastSync: clockNow().millisecondsSinceEpoch);
      final next = await wd.saveWird(pushed);
      if (!mounted) return;
      setState(() {
        _group = grp;
        _w = next;
        _err = '';
      });
    } catch (_) {
      if (mounted) setState(() => _err = 'مفيش نت دلوقتي، هيتزامن أول ما يرجع');
    }
  }

  Future<void> _bump(int n) async {
    final w = _w;
    if (w == null) return;
    HapticFeedback.selectionClick();
    final target = _target();
    final wasFinished = _finished() && w.pagesOn(wd.todayKey()) > 0;
    final next = await wd.addPages(w, n);
    if (!mounted) return;
    setState(() => _w = next);
    final now = next.pagesOn(wd.todayKey());
    final g = next.group;
    if (now >= target && target > 0 && g != null && g.memberId.isNotEmpty) {
      HapticFeedback.mediumImpact();
      try {
        final grp = await wd.markRead(g.code, g.memberId);
        if (mounted) setState(() => _group = grp);
      } catch (_) {
        next.pending.add(wd.todayKey());
        final q = await wd.saveWird(next);
        if (mounted) setState(() => _w = q);
      }
    } else if (wasFinished && now < target && g != null && g.memberId.isNotEmpty) {
      // تراجع: بيرجع مش خالص، والسيرفر بيحسب السلسلتين ويبلّغ المجموعة لو واحدة اتقطعت.
      try {
        final grp = await wd.markUnread(g.code, g.memberId);
        if (mounted) setState(() => _group = grp);
      } catch (_) {
        if (mounted) setState(() => _err = 'مش عارف أبلّغ المجموعة بالتراجع، اتأكد من النت وجرّب تاني');
      }
    }
  }

  int _target() {
    final g = _group;
    if (g != null && g.goal != null && g.share != null) return g.goalMet ? 0 : g.share!;
    return _w?.target ?? 4;
  }

  bool _finished() {
    final t = _target();
    final done = _w?.pagesOn(wd.todayKey()) ?? 0;
    return t <= 0 || done >= t;
  }

  wd.WardGoal get _goalDraft => wd.WardGoal(type: _gType, amount: _gType == 'khatma' ? 1 : _gAmount, days: _gDays);

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      final r = await wd.createGroup(_gName.text.trim().isEmpty ? 'ورد' : _gName.text.trim(),
          _me.text.trim().isEmpty ? 'أنا' : _me.text.trim(), _goalDraft);
      final w = _w!;
      w.group = (code: r.code, memberId: r.memberId, name: _gName.text.trim(), lastSync: clockNow().millisecondsSinceEpoch);
      final next = await wd.saveWird(w);
      if (!mounted) return;
      setState(() {
        _w = next;
        _group = r.group;
      });
    } catch (_) {
      if (mounted) setState(() => _err = 'مش عارف أعمل المجموعة، اتأكد من النت');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _join([String? override]) async {
    final c = wd.normalizeCode(override ?? _code.text);
    if (c.length < 4) {
      setState(() => _err = 'اكتب كود المجموعة');
      return;
    }
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      final r = await wd.joinGroup(c, _me.text.trim().isEmpty ? 'أنا' : _me.text.trim());
      final w = _w!;
      w.group = (code: r.code, memberId: r.memberId, name: r.group.name, lastSync: clockNow().millisecondsSinceEpoch);
      final next = await wd.saveWird(w);
      if (!mounted) return;
      setState(() {
        _w = next;
        _group = r.group;
        _code.clear();
        _preview = null;
      });
    } catch (e) {
      final m = e is wd.WirdApiError ? e.message : '';
      if (mounted) {
        setState(() => _err = m == 'not_found'
            ? 'الكود غلط'
            : m == 'group_full'
                ? 'المجموعة كاملة'
                : 'مش عارف أدخل المجموعة');
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _changeLimit(int delta) async {
    final g = _group;
    final mine = _w?.group;
    if (g == null || mine == null) return;
    final lo = g.limitMin;
    final hi = g.limitMax;
    var next = (g.maxMembers == 0 ? 10 : g.maxMembers) + delta;
    if (next < lo) next = lo;
    if (next > hi) next = hi;
    if (next == g.maxMembers) return;
    setState(() => _group = wd.WardGroup(
          code: g.code,
          name: g.name,
          today: g.today,
          streak: g.streak,
          maxMembers: next,
          limitMin: g.limitMin,
          limitMax: g.limitMax,
          ownerCanChange: g.ownerCanChange,
          isOwner: g.isOwner,
          goal: g.goal,
          share: g.share,
          shareNote: g.shareNote,
          shareFrom: g.shareFrom,
          membersChangedToday: g.membersChangedToday,
          progress: g.progress,
          goalMet: g.goalMet,
          daysLeft: g.daysLeft,
          events: g.events,
          turnId: g.turnId,
          turnName: g.turnName,
          members: g.members,
        ));
    try {
      final grp = await wd.setGroupLimit(mine.code, mine.memberId, next);
      if (mounted) setState(() => _group = grp);
    } catch (_) {
      if (mounted) setState(() => _err = 'مش عارف أعدّل الحد، اتأكد من النت');
    }
  }

  Future<void> _leave() async {
    final mine = _w?.group;
    if (mine == null) return;
    try {
      await wd.leaveGroup(mine.code, mine.memberId);
    } catch (_) {}
    final w = _w!;
    w.group = null;
    final next = await wd.saveWird(w);
    if (!mounted) return;
    setState(() {
      _w = next;
      _group = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final w = _w;
    if (w == null) return BaseeraLoading(t: t, label: 'بجيب وردك…');

    final target = _target();
    final done = w.pagesOn(wd.todayKey());
    final pct = target <= 0 ? 100 : ((done / (target < 1 ? 1 : target)) * 100).clamp(0, 100).round();
    final finished = _finished();
    final mine = w.group;
    final needsRejoin = mine != null && mine.memberId.isEmpty;
    final g = _group;
    final myTurn = g?.turnId != null && mine?.memberId == g?.turnId;

    return ListView(
      primary: false,
      padding: EdgeInsets.fromLTRB(16, topPad(context) + ds.bar + 30, 16, 150),
      children: [
        AppTitle('الورد اليومي', icon: 'flame', t: t),

        // النهاردة
        Glass(
          t: t,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  // A zero drawn as «٠» is a dot in Arabic numerals and read as a missing
                  // number, so the empty state says it in words instead.
                  done == 0
                      ? Text('ولا صفحة',
                          style: TextStyle(
                              color: t.muted, fontSize: 19, fontWeight: FontWeight.w600))
                      : Text('${ar(done)} / ${ar(target)}',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                              color: t.text, fontSize: 26, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text('صفحات النهاردة', style: TextStyle(color: t.muted, fontSize: 13)),
                ],
              ),
              const SizedBox(height: 12),
              TideBar(progress: pct / 100, height: 8, color: finished ? t.primary : t.gold, trackColor: t.glassBorder),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip(t, '+١', () => _bump(1)),
                  _chip(t, '+٢', () => _bump(2)),
                  _chip(t, '+٥', () => _bump(5)),
                  _chip(t, 'تراجع', () => _bump(-1), ghost: true),
                ],
              ),
              if (finished)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: [
                      AppIcon('checkCircle', size: 16, color: t.primary),
                      const SizedBox(width: 6),
                      Text(g?.goalMet == true ? 'الهدف خلص، مفيش صفحات مطلوبة تاني' : 'ورد النهاردة خلص',
                          style: TextStyle(color: t.primary, fontSize: 13)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // السلسلة
        Glass(
          t: t,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(child: _stat(t, w.streak, 'يوم متواصل')),
              Container(width: 1, height: 34, color: t.glassBorder),
              Expanded(child: _stat(t, w.best, 'أطول مدة')),
            ],
          ),
        ),
        const SizedBox(height: 18),

        Section('الورد مع الأصحاب', t: t),
        if (_err.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_err, textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFFE2765E), fontSize: 12)),
          ),

        if (mine == null) ...[
          _createCard(t),
          const SizedBox(height: 12),
          _joinCard(t),
        ],

        if (mine != null && needsRejoin)
          Glass(
            t: t,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Text(mine.name.isEmpty ? 'المجموعة' : mine.name, style: TextStyle(color: t.text, fontSize: 15)),
                  const Spacer(),
                  Text(mine.code, style: TextStyle(color: t.gold, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 4)),
                ]),
                _hint(t, 'العضوية محتاجة لمسة واحدة بس. وردك وسلسلتك وسلسلة المجموعة محفوظين على السيرفر ومش ضايعين.'),
                _primary(t, _busy ? '...' : 'ادخل تاني بالكود', () => _join(mine.code)),
              ],
            ),
          ),

        if (mine != null && !needsRejoin) _groupCard(t, mine, g, myTurn),
      ],
    );
  }

  Widget _stat(AppTheme t, int v, String label) => Column(
        children: [
          v == 0
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('لسه ما بدأتش',
                      style: TextStyle(color: t.muted, fontSize: 13.5, fontWeight: FontWeight.w600)),
                )
              : RollingNumber(ar('$v'),
                  style: TextStyle(color: t.gold, fontSize: 24, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: t.muted, fontSize: 12)),
        ],
      );

  Widget _hint(AppTheme t, String s) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(s, textAlign: TextAlign.right, style: TextStyle(color: t.muted, fontSize: 12, height: 1.5)),
      );

  Widget _chip(AppTheme t, String label, VoidCallback onTap, {bool ghost = false}) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: ghost ? Colors.transparent : t.gold.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ghost ? t.glassBorder : t.gold.withValues(alpha: 0.4)),
          ),
          child: Text(label, style: TextStyle(color: t.text, fontSize: 14)),
        ),
      );

  Widget _primary(AppTheme t, String label, VoidCallback onTap, {bool ghost = false}) => GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: 12),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: ghost ? t.gold.withValues(alpha: 0.13) : t.primary.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ghost ? t.gold.withValues(alpha: 0.4) : t.primary.withValues(alpha: 0.53)),
          ),
          child: Text(label, style: TextStyle(color: t.text, fontSize: 15, fontWeight: FontWeight.w600)),
        ),
      );

  // The field's name stays on screen above the box; a hint alone vanishes the moment he types.
  Widget _field(AppTheme t, TextEditingController c, String label, {TextInputType? keyboard, bool upper = false}) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, textAlign: TextAlign.right, style: TextStyle(color: t.muted, fontSize: 12)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              height: 44,
              decoration: BoxDecoration(
                color: t.glass,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.glassBorder),
              ),
              child: Center(
                child: TextField(
                  controller: c,
                  keyboardType: keyboard,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  textCapitalization: upper ? TextCapitalization.characters : TextCapitalization.none,
                  style: TextStyle(color: t.text, fontSize: 14),
                  decoration: const InputDecoration(isDense: true, border: InputBorder.none),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _createCard(AppTheme t) => Glass(
        t: t,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('اعمل مجموعة', style: TextStyle(color: t.text, fontSize: 15)),
            _field(t, _gName, 'اسم المجموعة'),
            _field(t, _me, 'اسمك'),
            _hint(t, 'هدف المجموعة'),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final k in const [('khatma', 'ختمة'), ('juz', 'أجزاء'), ('pages', 'صفحات')])
                    Chip2(k.$2, t: t, on: _gType == k.$1, onTap: () => setState(() {
                          _gType = k.$1;
                          _gAmount = k.$1 == 'juz' ? 5 : (k.$1 == 'pages' ? 20 : 1);
                        })),
                ],
              ),
            ),
            if (_gType != 'khatma')
              AppStepper(
                label: _gType == 'juz' ? 'عدد الأجزاء' : 'عدد الصفحات',
                value: _gAmount,
                onChange: (v) => setState(() => _gAmount = v),
                min: 1,
                max: _gType == 'juz' ? 30 : 604,
                step: _gType == 'pages' ? 5 : 1,
                t: t,
              ),
            AppStepper(
              label: 'في كام يوم',
              value: _gDays,
              onChange: (v) => setState(() => _gDays = v),
              min: 1,
              max: 365,
              step: _gDays > 14 ? 5 : 1,
              t: t,
            ),
            _hint(t,
                '${wd.goalLabel(_goalDraft)}. لو انتوا واحد، نصيبك ${ar(wd.sharePerMember(_goalDraft, 1))} صفحة في اليوم، ويتقسّم على الأعضاء كل ما حد يدخل.'),
            _primary(t, _busy ? '...' : 'اعمل المجموعة', _create),
          ],
        ),
      );

  Widget _joinCard(AppTheme t) => Glass(
        t: t,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ادخل بكود', style: TextStyle(color: t.text, fontSize: 15)),
            _field(t, _code, 'كود المجموعة (BSR123)', keyboard: TextInputType.visiblePassword, upper: true),
            if (_preview != null) ...[
              const SizedBox(height: 10),
              Text(_preview!.name, style: TextStyle(color: t.text, fontSize: 15)),
              _hint(
                t,
                '${_preview!.goal != null ? '${wd.goalLabel(_preview!.goal!)}. ' : ''}'
                'نصيبك النهاردة ${ar(_preview!.share)} صفحة'
                '${_preview!.goal != null && _preview!.shareIfYouJoin != _preview!.share ? '، ومن بكرة تقريبًا ${ar(_preview!.shareIfYouJoin)} لما تدخل.' : '.'}',
              ),
            ],
            _primary(t, 'ادخل', () => _join(), ghost: true),
          ],
        ),
      );

  Widget _groupCard(AppTheme t, ({String code, String memberId, String name, int lastSync}) mine, wd.WardGroup? g, bool myTurn) {
    final goal = g?.goal;
    final brokenToday = (g?.events ?? const <wd.GroupEvent>[])
        .where((e) => e.type == 'streak_broke' && e.date == g?.today)
        .toList();
    return Glass(
      t: t,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('كود المجموعة', style: TextStyle(color: t.text, fontSize: 15)),
              const Spacer(),
              Text(mine.code, style: TextStyle(color: t.gold, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 4)),
              const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: mine.code));
                  HapticFeedback.selectionClick();
                },
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: t.glass,
                        border: Border.all(color: t.glassBorder),
                      ),
                      child: Center(child: AppIcon('copy', size: 15, color: t.gold)),
                    ),
                  ),
                ),
              ),
            ],
          ),
          _hint(t, 'ابعت الكود ده لأصحابك يدخلوا بيه'),
          if (goal != null) ...[
            const SizedBox(height: 8),
            _hint(t, wd.goalLabel(goal)),
            _hint(
              t,
              g!.goalMet
                  ? 'الهدف خلص'
                  : 'نصيبك النهاردة ${ar(g.share ?? 0)} صفحة. ${g.shareNote ?? ''}',
            ),
            if (g.shareFrom != null && !g.goalMet)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'النصيب اتغيّر النهاردة من ${ar(g.shareFrom)} لـ ${ar(g.share ?? 0)} صفحة عشان عدد الأعضاء اتغيّر.',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.gold, fontSize: 12, height: 1.5),
                ),
              ),
            if (g.membersChangedToday && !g.goalMet)
              _hint(t, 'عدد الأعضاء اتغيّر النهاردة، فالنصيب هيتعدّل من بكرة. نصيب النهاردة زي ما هو.'),
            _hint(
              t,
              'المجموعة قرت ${ar(g.progress)} من ${ar(goal.pages)} صفحة'
              '${g.daysLeft != null && !g.goalMet ? '، فاضل ${ar(g.daysLeft!)} يوم' : ''}',
            ),
            if (g.goalMet)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  g.events.any((e) => e.type == 'goal_met' && e.early)
                      ? 'خلصتوا قبل الميعاد. مفيش صفحات هتتوزع تاني.'
                      : 'خلصتوا الهدف. مفيش صفحات هتتوزع تاني.',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.primary, fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
          ],
          for (final e in brokenToday)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'سلسلة المجموعة اتقطعت: ${e.by} رجّع ورد النهاردة، وكانت ${ar(e.from ?? 0)} يوم.',
                textAlign: TextAlign.right,
                style: const TextStyle(color: Color(0xFFE2765E), fontSize: 12, height: 1.5),
              ),
            ),
          if ((g?.streak ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  AppIcon('flame', size: 13, color: t.gold),
                  const SizedBox(width: 6),
                  Text('المجموعة متواصلة ${ar(g!.streak)} يوم', style: TextStyle(color: t.gold, fontSize: 12.5)),
                ],
              ),
            ),
          if (g != null && g.isOwner && g.ownerCanChange)
            AppStepper(
              label: 'حد الأعضاء',
              value: g.maxMembers,
              onChange: (v) {
                final d = v - g.maxMembers;
                if (d != 0) _changeLimit(d);
              },
              min: g.limitMin,
              max: g.limitMax,
              t: t,
            ),
          if (myTurn)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('الدور النهاردة عليك',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: t.primary, fontSize: 14, fontWeight: FontWeight.w600)),
            ),
          if (g?.turnName != null && !myTurn)
            _hint(t, 'الدور النهاردة على ${g!.turnName}'),
          if (g == null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: BaseeraLoading(t: t, size: 34),
            ),
          for (final m in g?.members ?? const <wd.GroupMember>[])
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: t.glassBorder))),
              child: Row(
                children: [
                  AppIcon(m.readToday ? 'checkCircle' : 'clock', size: 16, color: m.readToday ? t.primary : t.muted),
                  const SizedBox(width: 8),
                  Text(ar('${m.streak}'), style: TextStyle(color: t.gold, fontSize: 13)),
                  const Spacer(),
                  Text('${m.name}${m.id == mine.memberId ? ' (أنت)' : ''}',
                      style: TextStyle(color: t.text, fontSize: 15)),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Wrap(
              spacing: 8,
              children: [
                _chip(t, 'تحديث', () => _sync(mine.code)),
                _chip(t, 'اخرج', _leave, ghost: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
