import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'calendar.dart';
import 'job.dart';
import 'online.dart';
import 'profile.dart';
import 'request.dart';
import 'requests.dart';
import 'reviews.dart';
import 'tabs.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => Loaded(
        screen: 'technician/home',
        frame: (context, state) => BrandPage(top: const _Top(), children: [SizedBox(height: 420, child: state)]),
        waiting: const Waiting(padding: EdgeInsets.zero),
        builder: (context, data, refresh) => _Home(home: (data as Map).cast<String, dynamic>(), refresh: refresh),
      );
}

class _Top extends StatelessWidget {
  const _Top({this.profile});
  final Json? profile;

  @override
  Widget build(BuildContext context) {
    final app = context.app, p = profile, first = app.user.str('displayName').split(' ').first;
    final hello = switch (partOfDay()) { 'morning' => 'Good morning', 'afternoon' => 'Good afternoon', _ => 'Good evening' };
    final suspended = p?.str('verificationStatus') == 'suspended';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${context.t(hello)}, $first', style: context.text.titleMedium!.copyWith(color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (p != null)
              Row(children: [
                Icon(suspended ? LucideIcons.shieldAlert : LucideIcons.shieldCheck, size: 15, color: context.c.highlight),
                const SizedBox(width: 6),
                Flexible(child: Text(context.t(suspended ? 'Suspended' : 'Verified technician'), style: context.text.bodySmall!.copyWith(color: Colors.white.withValues(alpha: 0.85)))),
              ]),
          ]),
        ),
        const SizedBox(width: 10),
        TopIcons(onPhoto: () => TechnicianTabs.go(context, TechnicianTabs.account)),
      ]),
      const SizedBox(height: 20),
      Headline(context.t('Ready for'), context.t('the next job?')),
      if (p != null) ...[const SizedBox(height: 18), OnlineSwitch(online: p.str('availability') == 'online', suspended: suspended)],
    ]);
  }
}

class _Home extends StatelessWidget {
  const _Home({required this.home, required this.refresh});
  final Json home;
  final Future<void> Function() refresh;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, profile = home.child('profile')!, jobs = home.child('jobs'), queue = home.child('requests');
    final requests = queue?.list('requests') ?? const <Json>[], suspended = profile.str('verificationStatus') == 'suspended';
    final active = [...?jobs?.list('activeWork'), ...?jobs?.list('assigned')], visits = home.list('upcomingVisits');
    final offers = home.list('pendingOffers'), awaiting = home.child('quotations')?.list('awaiting') ?? const <Json>[];
    final waiting = [
      for (final o in offers) _Waiting(title: o.str('title'), detail: t('Visit offer'), amount: o.whole('inspectionFeeLkr'), at: o.time('sentAt'), onTap: () => open(context, RequestScreen(id: o.str('requestId')))),
      for (final q in awaiting)
        _Waiting(
          title: q.str('title'),
          detail: t('Quotation'),
          amount: q.whole('totalLkr'),
          at: q.time('at'),
          onTap: () => open(context, q.maybe('bookingId') == null ? RequestScreen(id: q.str('requestId')) : JobScreen(id: q.str('bookingId'))),
        ),
    ];
    void go(int tab) => TechnicianTabs.go(context, tab);
    return BrandPage(onRefresh: refresh, top: _Top(profile: profile), children: [
      SuspendedNote(profile: profile),
      const EmailNote(),
      _Numbers(profile: profile, visits: visits.length),
      if (active.isNotEmpty) ...[
        SectionTitle(t('Work under way'), action: t('See all'), onAction: () => go(TechnicianTabs.jobs)),
        for (final job in active.take(3)) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Now(booking: job)),
      ],
      if (!suspended) ...[
        SectionTitle(t('Requests for you'), action: requests.isEmpty ? null : t('See all'), onAction: () => go(TechnicianTabs.requests)),
        if (requests.isEmpty)
          Panel(
            child: Row(children: [
              Container(width: 46, height: 46, decoration: BoxDecoration(color: context.c.accent, shape: BoxShape.circle), child: Icon(LucideIcons.inbox, size: 21, color: toneOf(context, Tone.brand).text)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t(queue == null ? "This didn't load" : 'No open requests right now'), style: context.text.titleMedium),
                  Text(t('Requests in your categories and districts appear here.'), style: context.text.bodySmall),
                ]),
              ),
            ]),
          ),
        for (final r in requests.take(3)) Padding(padding: const EdgeInsets.only(bottom: 10), child: QueueCard(request: r, technician: () => queue?.child('technician'))),
      ],
      SectionTitle(t('Your next seven days'), action: t('Calendar'), onAction: () => open(context, const CalendarScreen())),
      _Week(profile: profile, visits: visits),
      if (waiting.isNotEmpty) ...[SectionTitle(t('Waiting on customers')), for (final w in waiting.take(4)) Padding(padding: const EdgeInsets.only(bottom: 10), child: w)],
      if ((profile.child('completion') ?? const {}).whole('percent', 100) < 100) ...[gap16, CompletionPanel(profile: profile)],
    ]);
  }
}

/// Rating, jobs done and visits booked.
class _Numbers extends StatelessWidget {
  const _Numbers({required this.profile, required this.visits});
  final Json profile;
  final int visits;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, count = profile.whole('ratingCount');
    Widget box(IconData icon, String value, String label, Color ink, VoidCallback onTap) => Expanded(
          child: Panel(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 18, color: ink),
                const SizedBox(width: 6),
                Flexible(child: FittedBox(child: Text(value, style: context.text.headlineSmall!.copyWith(height: 1.2)))),
              ]),
              const SizedBox(height: 3),
              // One long word, in Tamil: smaller rather than broken in two.
              FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: context.text.bodySmall)),
            ]),
          ),
        );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        box(Icons.star_rounded, count == 0 ? '–' : profile.number('ratingAverage').toStringAsFixed(1), t('Rating'), context.c.star, () => open(context, const ReviewsScreen())),
        const SizedBox(width: 10),
        box(LucideIcons.circleCheckBig, '${profile.whole('completedJobs')}', t('Completed'), context.c.success, () => TechnicianTabs.go(context, TechnicianTabs.jobs)),
        const SizedBox(width: 10),
        box(LucideIcons.calendarDays, '$visits', t('Visits'), context.c.primary, () => open(context, const CalendarScreen())),
      ]),
    );
  }
}

/// A job that's under way, with what to do next.
class _Now extends StatelessWidget {
  const _Now({required this.booking});
  final Json booking;

  @override
  Widget build(BuildContext context) {
    final stage = booking.child('stage') ?? const {}, status = booking.str('status');
    return Panel(
      onTap: () => open(context, JobScreen(id: booking.str('id'))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(booking.str('title'), style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
        Text('${context.t(booking.str('serviceName'))} · ${placeText(context, booking)}', style: context.text.bodySmall),
        const SizedBox(height: 11),
        StepBar(count: stage.whole('count', 1), done: stage.whole('index'), half: true),
        const SizedBox(height: 11),
        Tag(context.t(bookingStatusLabels[status] ?? ''), tone: bookingStatusTones[status] ?? Tone.neutral),
        const SizedBox(height: 6),
        Text(stage.str('next'), style: context.text.bodyMedium),
      ]),
    );
  }
}

/// An offer or a quotation the customer hasn't decided on.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.title, required this.detail, required this.amount, required this.at, required this.onTap});
  final String title, detail;
  final int amount;
  final DateTime? at;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(LucideIcons.hourglass, size: 20, color: toneOf(context, Tone.warning).text),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.text.titleMedium),
              Text([detail, if (at != null) formatAgo(at!, context.app.t)].join(' · '), style: context.text.bodySmall),
            ]),
          ),
          const SizedBox(width: 10),
          Text(feeText(context, amount), style: context.text.titleMedium),
        ]),
      );
}

/// Seven days with a dot for each booked part of the day.
class _Week extends StatelessWidget {
  const _Week({required this.profile, required this.visits});
  final Json profile;
  final List<Json> visits;

  @override
  Widget build(BuildContext context) {
    final app = context.app, c = context.c, today = colomboToday(), works = profile.strings('workingDays'), off = profile.strings('unavailableDates');
    final next = visits.firstOrNull;
    return Panel(
      onTap: () => open(context, const CalendarScreen()),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Builder(builder: (context) {
                final day = addDays(today, i), booked = [for (final v in visits) if (v.str('date') == day) v].length;
                final free = !off.contains(day) && (works.isEmpty || works.contains(weekdayOf(day)));
                return Semantics(
                  label: '${formatDay(day, app.lang)}: ${booked > 0 ? app.t.n(booked, '{n} visit', '{n} visits') : app.t(free ? 'Free#time' : 'Off')}',
                  excludeSemantics: true,
                  child: Column(children: [
                    FittedBox(child: Text(context.t(shortWeekdayLabels[weekdayOf(day)]!), style: context.text.bodySmall!.copyWith(fontSize: 11.5))),
                    const SizedBox(height: 6),
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: booked > 0 ? c.highlight : i == 0 ? c.accent : null, shape: BoxShape.circle),
                      child: Text('${dateOf(day).day}', style: context.text.titleMedium!.copyWith(color: booked > 0 ? const Color(0xFF3B2405) : free ? c.foreground : c.input)),
                    ),
                    const SizedBox(height: 5),
                    SizedBox(height: 6, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var n = 0; n < booked && n < 3; n++) Container(width: 5, height: 5, margin: const EdgeInsets.symmetric(horizontal: 1.5), decoration: BoxDecoration(color: c.urgent, shape: BoxShape.circle))])),
                  ]),
                );
              }),
            ),
        ]),
        const Divider(height: 24),
        if (next == null)
          Text(context.t('No visits booked yet.'), style: context.text.bodyMedium!.copyWith(color: c.mutedForeground))
        else
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t('Next visit'), style: context.text.bodySmall),
            Text(next.str('title'), style: context.text.titleMedium),
            IconLine(LucideIcons.clock, slotText(context, next), color: c.foreground),
          ]),
      ]),
    );
  }
}
