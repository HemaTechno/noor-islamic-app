import 'package:flutter/material.dart';

import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class WirdScreen extends StatefulWidget {
  final AppTheme t;
  final VoidCallback onChanged;
  const WirdScreen({super.key, required this.t, required this.onChanged});

  @override
  State<WirdScreen> createState() => _WirdScreenState();
}

class _WirdScreenState extends State<WirdScreen> {
  Future<void> _add(int n) async {
    final today = dayKey();
    final cur = Store.wird.days[today] ?? 0;
    setState(() {
      Store.wird.days[today] = (cur + n).clamp(0, 604);
    });
    await Store.saveWird();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final today = dayKey();
    final read = Store.wird.days[today] ?? 0;
    final target = Store.wird.target;
    final done = read >= target && read > 0;
    final streak = Store.streak();

    return ListView(
      padding: const EdgeInsets.fromLTRB(ds.pad, 8, ds.pad, ds.pad),
      children: [
        Text('الورد اليومي',
            style: TextStyle(color: t.text, fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('ورد ثابت كل يوم، بيحسب لوحده من غير نت.',
            style: TextStyle(color: t.muted, fontSize: 12)),
        const SizedBox(height: ds.gap),
        Glass(
          t: t,
          strong: true,
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: ds.pad),
          child: Column(
            children: [
              Text(ar('$read'), style: TextStyle(color: done ? t.primary : t.gold, fontSize: 54, fontWeight: FontWeight.w800, height: 1)),
              Text('من ${ar('$target')} صفحات', style: TextStyle(color: t.muted, fontSize: 13)),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < target; i++)
                    Container(
                      width: 26,
                      height: 26,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < read ? t.primary : Colors.transparent,
                        border: Border.all(color: i < read ? t.primary : t.glassEdge, width: 1.5),
                      ),
                      child: i < read ? const Icon(Icons.check, size: 15, color: Colors.white) : null,
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _round(t, Icons.remove, () => _add(-1)),
                  const SizedBox(width: 14),
                  _round(t, Icons.add, () => _add(1), primary: true),
                ],
              ),
              if (done) ...[
                const SizedBox(height: 14),
                Text('تم ورد اليوم، تقبّل الله.', style: TextStyle(color: t.primary, fontSize: 13, fontWeight: FontWeight.w700)),
              ],
            ],
          ),
        ),
        const SizedBox(height: ds.gap),
        Glass(
          t: t,
          child: Row(
            children: [
              Icon(Icons.local_fire_department_outlined, color: streak > 0 ? const Color(0xFFFFB02E) : t.muted, size: 26),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ar('$streak'), style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w800)),
                  Text('يوم متتالي', style: TextStyle(color: t.muted, fontSize: 11)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: ds.gap),
        Glass(
          t: t,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('آخر أسبوع', style: TextStyle(color: t.muted, fontSize: 12)),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 6; i >= 0; i--)
                    _day(t, DateTime.now().subtract(Duration(days: i))),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: ds.gap),
        Glass(
          t: t,
          child: Row(
            children: [
              Expanded(
                child: Text('هدف اليوم', style: TextStyle(color: t.text, fontSize: 14)),
              ),
              _step(t, () {
                if (Store.wird.target <= 1) return;
                setState(() => Store.wird.target -= 1);
                Store.saveWird();
              }, Icons.remove_circle_outline),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(ar('$target'), style: TextStyle(color: t.gold, fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              _step(t, () {
                if (Store.wird.target >= 20) return;
                setState(() => Store.wird.target += 1);
                Store.saveWird();
              }, Icons.add_circle_outline),
            ],
          ),
        ),
      ],
    );
  }

  Widget _day(AppTheme t, DateTime d) {
    final v = Store.wird.days[dayKey(d)] ?? 0;
    final full = v >= Store.wird.target && v > 0;
    final isToday = dayKey(d) == dayKey();
    const names = ['اث', 'ثل', 'أر', 'خم', 'جم', 'سب', 'أح'];
    return Column(
      children: [
        Text(names[d.weekday - 1],
            style: TextStyle(color: isToday ? t.gold : t.muted, fontSize: 11, fontWeight: isToday ? FontWeight.w800 : FontWeight.w500)),
        const SizedBox(height: 6),
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: full ? t.primary : t.text.withValues(alpha: 0.06),
            border: Border.all(color: isToday ? t.gold.withValues(alpha: 0.6) : Colors.transparent),
          ),
          alignment: Alignment.center,
          child: Text(full ? '' : ar('$v'), style: TextStyle(color: t.muted, fontSize: 10)),
        ),
      ],
    );
  }

  Widget _round(AppTheme t, IconData icon, VoidCallback onTap, {bool primary = false}) => Material(
        color: primary ? t.primary : Colors.transparent,
        shape: CircleBorder(side: BorderSide(color: primary ? t.primary : t.glassEdge)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 58,
            height: 58,
            child: Icon(icon, color: primary ? Colors.white : t.text, size: 26),
          ),
        ),
      );

  Widget _step(AppTheme t, VoidCallback onTap, IconData icon) => IconButton(
        onPressed: onTap,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, color: t.muted, size: 20),
      );
}
