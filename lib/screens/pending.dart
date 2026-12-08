import 'package:flutter/material.dart';

import '../theme.dart';

/// Temporary marker for a screen that has not been ported yet. Never ships.
class PendingScreen extends StatelessWidget {
  final AppTheme t;
  final String title;
  const PendingScreen({super.key, required this.t, required this.title});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('$title — قيد النقل',
          style: TextStyle(color: t.muted, fontSize: 14)),
    );
  }
}
