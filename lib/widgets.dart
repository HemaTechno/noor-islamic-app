import 'package:flutter/material.dart';

import 'icons.dart';
import 'theme.dart';

class AppBackground extends StatelessWidget {
  final AppTheme t;
  final Widget child;
  const AppBackground({super.key, required this.t, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.bgTop, t.bgMid, t.bgBottom],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: child,
    );
  }
}

class Glass extends StatelessWidget {
  final AppTheme t;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool strong;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  const Glass({
    super.key,
    required this.t,
    required this.child,
    this.padding = const EdgeInsets.all(ds.pad),
    this.strong = false,
    this.onTap,
    this.color,
    this.radius = ds.radius,
  });

  @override
  Widget build(BuildContext context) {
    final body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ??
            Color.alphaBlend(t.text.withValues(alpha: strong ? 0.075 : 0.045), t.bgMid),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: t.glassBorder, width: 1),
      ),
      child: child,
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: body,
      ),
    );
  }
}

class Dock extends StatelessWidget {
  final AppTheme t;
  final int index;
  final ValueChanged<int> onTap;
  const Dock({super.key, required this.t, required this.index, required this.onTap});

  // نفس شريط النسخة القديمة: أيقونة فوق، اسم صغير تحتها، والعنصر المفتوح في كبسولة بلون الثيم.
  static const _items = [
    ('mosque', 'الصلوات'),
    ('book', 'القرآن'),
    ('flame', 'الورد'),
    ('heart', 'الأذكار'),
    ('settings', 'الإعدادات'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(ds.pad, 0, ds.pad, ds.gap),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: t.tabBg,
        borderRadius: BorderRadius.circular(ds.radiusPill),
        border: Border.all(color: t.glassBorder),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _items.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(
                    color: i == index ? t.primary.withValues(alpha: 0.16) : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(_items[i].$1,
                          size: 21, color: i == index ? t.primary : t.muted, stroke: 1.7),
                      const SizedBox(height: 3),
                      Text(
                        _items[i].$2,
                        style: TextStyle(
                          fontSize: 9.5,
                          color: i == index ? t.primary : t.muted,
                          fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
