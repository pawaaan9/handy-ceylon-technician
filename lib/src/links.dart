import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'application.dart';
import 'calendar.dart';
import 'earnings.dart';
import 'job.dart';
import 'profile.dart';
import 'request.dart';
import 'requests.dart';
import 'reviews.dart';

/// The screen for one of the website's addresses, as notifications and answers name them.
Widget? technicianPage(String link) {
  final chat = RegExp(r'#messages-([A-Za-z0-9_-]+)$').firstMatch(link)?[1];
  if (chat != null) return ChatScreen(id: chat);
  final parts = Uri.tryParse(link)?.pathSegments ?? const [];
  return switch (parts) {
    ['technician', 'jobs', final id] => JobScreen(id: id),
    ['technician', 'requests', final id] => RequestScreen(id: id),
    ['technician', 'requests'] => const RequestsPage(alone: true),
    ['technician', 'application'] => const ApplicationScreen(),
    ['technician', 'profile'] => const ProfileScreen(),
    ['technician', 'calendar'] => const CalendarScreen(),
    ['technician', 'earnings'] => const EarningsScreen(),
    ['technician', 'reviews'] => const ReviewsScreen(),
    ['customer', ...] => const _OtherApp(),
    _ => null,
  };
}

/// News about something this person asked for as a customer, which is followed in the other app.
class _OtherApp extends StatelessWidget {
  const _OtherApp();
  @override
  Widget build(BuildContext context) => SubPage(
        title: context.t('My requests'),
        body: Center(child: SingleChildScrollView(child: EmptyState(icon: LucideIcons.house, title: context.t('Continue in the customer app'), body: context.t('Services you asked for are in the Handy Ceylon app. Log in there with the same account.')))),
      );
}
