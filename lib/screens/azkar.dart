import 'package:flutter/material.dart';

import '../azkar_data.dart';
import '../icons.dart';
import '../theme.dart';
import '../widgets.dart';

class AzkarScreen extends StatelessWidget {
  final AppTheme t;
  const AzkarScreen({super.key, required this.t});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(ds.pad, 8, ds.pad, ds.pad),
      children: [
        Text('الأذكار', style: TextStyle(color: t.text, fontSize: 20, fontWeight: FontWeight.w800, height: 1.3)),
        const SizedBox(height: 4),
        Text('من $azkarSource، كاملة على الجهاز.',
            style: TextStyle(color: t.muted, fontSize: 11.5, height: 1.6)),
        const SizedBox(height: ds.gap),
        for (final c in azkarCategories) ...[
          Glass(
            t: t,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => AzkarDetail(category: c, t: t)),
            ),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: ds.pad),
            child: Row(
              children: [
                Expanded(
                  child: Text(c.title,
                      style: TextStyle(color: t.text, fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                Text(ar('${c.items.length}'), style: TextStyle(color: t.muted, fontSize: 12)),
                const SizedBox(width: 6),
                AppIcon('chevL', color: t.muted.withValues(alpha: 0.8), size: 16),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class AzkarDetail extends StatefulWidget {
  final AzkarCategory category;
  final AppTheme t;
  const AzkarDetail({super.key, required this.category, required this.t});

  @override
  State<AzkarDetail> createState() => _AzkarDetailState();
}

class _AzkarDetailState extends State<AzkarDetail> {
  late List<int> _left;

  @override
  void initState() {
    super.initState();
    _left = widget.category.items.map((d) => d.count).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final items = widget.category.items;
    final doneCount = _left.where((x) => x == 0).length;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: t.bgTop,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(widget.category.title, style: TextStyle(color: t.text, fontSize: 17, fontWeight: FontWeight.w700)),
          iconTheme: IconThemeData(color: t.text),
        ),
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [t.bgTop, t.bgMid, t.bgBottom],
            ),
          ),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(ds.pad, 8, ds.pad, 24),
            itemCount: items.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('خلصت ${ar('$doneCount')} من ${ar('${items.length}')}',
                      style: TextStyle(color: t.muted, fontSize: 12)),
                );
              }
              final idx = i - 1;
              final d = items[idx];
              final left = _left[idx];
              return Glass(
                t: t,
                onTap: () {
                  if (left > 0) setState(() => _left[idx] = left - 1);
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.text,
                      style: TextStyle(color: left == 0 ? t.muted : t.text, fontSize: 15, height: 1.9),
                    ),
                    if (d.note != null) ...[
                      const SizedBox(height: 8),
                      Text(d.note!, style: TextStyle(color: t.muted, fontSize: 11, height: 1.7)),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: left == 0 ? t.primary.withValues(alpha: 0.2) : t.text.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            left == 0 ? 'تم' : ar('$left'),
                            style: TextStyle(
                              color: left == 0 ? t.primary : t.gold,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
