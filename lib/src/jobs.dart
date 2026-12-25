import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'job.dart';
import 'tabs.dart';

/// The third tab: jobs this technician has taken on.
class JobsPage extends StatefulWidget {
  const JobsPage({super.key});
  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  String _status = 'active';

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, active = _status == 'active' || _status == 'all';
    const groups = {'active': 'In progress', 'completed': 'Completed', 'cancelled': 'Cancelled', 'all': 'All'};
    return SheetPage(
      top: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('My jobs'), style: context.text.headlineMedium!.copyWith(color: Colors.white)),
          Text(t("Jobs you've taken on, most recently updated first."), style: context.text.bodySmall!.copyWith(color: Colors.white.withValues(alpha: 0.85))),
        ]),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 0, 2),
          child: Centered(child: SizedBox(width: double.infinity, child: Chips<String>(scroll: true, choices: [for (final e in groups.entries) (value: e.key, label: t(e.value))], chosen: {_status}, onTap: (v) => setState(() => _status = v)))),
        ),
        Expanded(
          child: PagedList(
            screen: 'technician/jobs',
            params: {'status': _status},
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            empty: EmptyState(
              icon: LucideIcons.briefcaseBusiness,
              title: t(active ? 'No active jobs' : 'Nothing here'),
              body: t(active ? 'Accept an urgent request, or wait for a customer to choose your offer or quotation.' : 'Try another filter.'),
              action: active ? t('Browse job requests') : null,
              onAction: () => TechnicianTabs.go(context, TechnicianTabs.requests),
            ),
            item: (context, job) => JobCard(booking: job, onTap: () => open(context, JobScreen(id: job.str('id')))),
          ),
        ),
      ]),
    );
  }
}
