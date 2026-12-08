import 'package:flutter/material.dart';

import 'theme.dart';

class AppBackground extends StatelessWidget {
  final AppTheme t;
  final Widget child;
  const AppBackground({super.key, required this.t, required this.child});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.bgTop, t.bgMid, t.bgBottom],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -size.height * 0.25,
            left: -size.width * 0.4,
            width: size.width * 1.6,
            height: size.height * 0.7,
            child: _glow(t.orb1),
          ),
          Positioned(
            top: size.height * 0.45,
            left: size.width * 0.05,
            width: size.width * 1.2,
            height: size.height * 0.55,
            child: _glow(t.orb2),
          ),
          Positioned(
            top: size.height * 0.05,
            left: size.width * 0.15,
            width: size.width * 1.0,
            height: size.height * 0.4,
            child: _glow(t.orb3),
          ),
          child,
        ],
      ),
    );
  }

  Widget _glow(Color c) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(colors: [c, c.withValues(alpha: 0)]),
        ),
      );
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
        color: color ?? (strong ? t.glassStrong : t.card),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: t.glassBorder),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 64,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      (t.light ? Colors.white : Colors.white).withValues(alpha: t.light ? 0.5 : 0.07),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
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

  static const _items = [
    (Icons.mosque_outlined, 'الرئيسية'),
    (Icons.play_circle_outline, 'القرآن'),
    (Icons.menu_book_outlined, 'الورد'),
    (Icons.nights_stay_outlined, 'الأذكار'),
    (Icons.settings_outlined, 'الإعدادات'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(ds.pad, 0, ds.pad, ds.gap),
      height: ds.bar,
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
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(_items[i].$1, size: 22, color: i == index ? t.primary : t.muted),
                    const SizedBox(height: 2),
                    Text(
                      _items[i].$2,
                      style: TextStyle(
                        fontSize: 11,
                        color: i == index ? t.primary : t.muted,
                        fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
