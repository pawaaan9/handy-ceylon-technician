import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'application.dart';
import 'tabs.dart';

/// Approved technicians get their tabs. Everyone else applies here, and follows their application.
class Gate extends StatelessWidget {
  const Gate({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return switch (app.user.maybe('role')) {
      'technician' => const TechnicianTabs(),
      'customer' => app.applicationStatus == null ? const ApplyPage() : const ApplicationScreen(first: true),
      _ => PauseScreen(icon: LucideIcons.monitorCog, title: context.t('This account works on the website'), body: context.t('Administrators sign in at the Handy Ceylon website. Use another account here.')),
    };
  }
}
