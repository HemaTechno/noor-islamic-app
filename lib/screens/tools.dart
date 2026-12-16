import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';
import 'dhikr_audio.dart';
import 'hadith.dart';
import 'qibla.dart';
import 'ruqyah.dart';
import 'streak.dart';
import 'pending.dart';
import 'salawat.dart';
import 'tasbih.dart';

/// أدوات — the same five tools in the same pill bar as the old app.
class ToolsScreen extends StatefulWidget {
  final AppTheme t;
  const ToolsScreen({super.key, required this.t});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  // الرقية الشرعية أول حاجة في التاب وبتفتح لوحدها، عشان تبقى باينة من غير بحث.
  String _tab = 'ruqyah';

  static const _items = <({String id, String label, String icon})>[
    (id: 'ruqyah', label: 'الرقية الشرعية', icon: 'heart'),
    (id: 'hadith', label: 'الحديث', icon: 'book'),
    (id: 'qibla', label: 'القبلة', icon: 'qibla'),
    (id: 'tasbih', label: 'السبحة', icon: 'tasbih'),
    (id: 'salawat', label: 'الصلاة', icon: 'sparkles'),
    (id: 'audio', label: 'ذكر صوتي', icon: 'volume'),
    (id: 'streak', label: 'الاستريك', icon: 'flame'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final top = MediaQuery.of(context).padding.top + ds.bar + 22;
    return Stack(
      children: [
        Positioned.fill(
          child: Column(
            children: [
              SizedBox(height: top),
              Expanded(
                child: ClipRect(
                  child: switch (_tab) {
                'salawat' => SalawatView(t: t),
                'qibla' => QiblaView(t: t),
                'tasbih' => TasbihView(t: t),
                'audio' => DhikrAudioView(t: t),
                'ruqyah' => RuqyahView(t: t),
                'streak' => StreakView(t: t),
                    'hadith' => HadithView(t: t),
                    _ => PendingScreen(t: t, title: 'الحديث'),
                  },
                ),
              ),
            ],
          ),
        ),
        Sidebar(items: _items, value: _tab, t: t, onChange: (v) => setState(() => _tab = v)),
      ],
    );
  }
}
