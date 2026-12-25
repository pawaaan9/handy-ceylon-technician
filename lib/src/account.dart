import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'calendar.dart';
import 'earnings.dart';
import 'profile.dart';
import 'reviews.dart';

/// The fifth tab: the person, their profile and earnings, and the settings.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = app.t, user = app.user;
    const white = Colors.white;
    return BrandPage(
      onRefresh: app.refreshUser,
      top: Row(children: [
        const PhotoEditor(size: 84, onColour: true),
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(user.str('displayName'), style: context.text.headlineSmall!.copyWith(color: white), maxLines: 2, overflow: TextOverflow.ellipsis),
            for (final line in [user.str('email'), formatMobile(user.maybe('phoneNumber'))])
              if (line.isNotEmpty) Text(line, style: context.text.bodySmall!.copyWith(color: white.withValues(alpha: 0.85)), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ]),
      children: [
        const EmailNote(),
        MenuCard([
          MenuLine(icon: LucideIcons.idCard, label: t('Profile and services'), detail: t('Bio, services, districts, credentials and documents.'), onTap: () => open(context, const ProfileScreen())),
          MenuLine(icon: LucideIcons.calendarDays, label: t('Calendar and availability'), detail: t('Working days, hours, days off and booked visits.'), onTap: () => open(context, const CalendarScreen())),
          MenuLine(icon: LucideIcons.wallet, label: t('Earnings'), detail: t('Your share of every settled job'), onTap: () => open(context, const EarningsScreen())),
          MenuLine(icon: LucideIcons.star, label: t('Reviews'), onTap: () => open(context, const ReviewsScreen())),
        ]),
        const SettingsPart(),
      ],
    );
  }
}
