import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'job.dart';

/// What was earned, how it was shared, and where each job's money stands.
class EarningsScreen extends StatelessWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.app.t;
    return SubPage(
      title: t('Earnings'),
      body: PagedList(
        screen: 'technician/earnings',
        pageIn: 'page',
        header: _header,
        empty: EmptyState(icon: LucideIcons.wallet, title: t('Nothing here yet'), body: t('Jobs appear here once a fee or price is agreed.')),
        item: _row,
      ),
    );
  }

  Widget _header(BuildContext context, Json answer) {
    final t = context.app.t, c = context.c, s = answer.child('settled');
    const white = Colors.white;
    final share = s?.whole('technicianShareLkr') ?? 0, commission = s?.whole('commissionLkr') ?? 0, jobs = s?.whole('jobs') ?? 0;
    Widget key(Color color, String label, int amount) => Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 5, right: 8), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: context.text.bodySmall!.copyWith(color: white.withValues(alpha: 0.85))),
                Text(formatLkr(amount), style: context.text.titleSmall!.copyWith(color: white)),
              ]),
            ),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: c.brand, borderRadius: BorderRadius.circular(Corners.large)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t('Your share of every settled job'), style: context.text.bodyMedium!.copyWith(color: white.withValues(alpha: 0.88))),
          const SizedBox(height: 4),
          FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(s == null ? '–' : formatLkr(share), style: context.text.displaySmall!.copyWith(color: white))),
          Text(s == null ? t("This didn't load") : t.n(jobs, '{n} settled job', '{n} settled jobs'), style: context.text.bodySmall!.copyWith(color: white.withValues(alpha: 0.85))),
          if (jobs > 0 && share + commission > 0) ...[
            const SizedBox(height: 18),
            ExcludeSemantics(
              child: SizedBox(
                height: 14,
                child: Row(children: [
                  Expanded(flex: share.clamp(1, 1 << 30), child: DecoratedBox(decoration: BoxDecoration(color: c.highlight, borderRadius: const BorderRadius.horizontal(left: Radius.circular(7), right: Radius.circular(3))))),
                  const SizedBox(width: 3),
                  Expanded(flex: commission.clamp(1, 1 << 30), child: const DecoratedBox(decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.horizontal(left: Radius.circular(3), right: Radius.circular(7))))),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [key(c.highlight, t('You'), share), const SizedBox(width: 12), key(Colors.white38, t('Commission'), commission)]),
          ],
        ]),
      ),
      gap12,
      Note(t("Money customers pay online is held by Handy Ceylon. It becomes yours when it's marked settled.")),
      if (answer.str('environment') != 'live') ...[gap12, Note('${t(answer.str('environment') == 'sandbox' ? 'PayHere sandbox.' : 'Test mode.')} ${t('No real money moves.')}', tone: Tone.warning)],
      SectionTitle(t('Jobs and settlement')),
    ]);
  }

  Widget _row(BuildContext context, Json e) {
    final t = context.app.t, position = e.child('position') ?? const {}, amounts = position.child('amounts'), state = position.str('state'), payout = amounts?.whole('payoutLkr') ?? 0;
    return Panel(
      onTap: () => open(context, JobScreen(id: e.str('bookingId'))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(e.str('title'), style: context.text.titleMedium),
        gap4,
        Row2(t('Customer payment'), t(accountStatusLabels[e.str('status')] ?? '')),
        Row2(t('Collected'), '${formatLkr(e.whole('collectedLkr'))} / ${formatLkr(e.whole('totalLkr')).substring(4)}'),
        if (amounts != null) Row2(t('Your share'), formatLkr(amounts.whole('technicianShareLkr')), strong: true),
        gap8,
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Tag(t(settlementLabels[state] ?? ''), tone: settlementTones[state] ?? Tone.neutral),
          if (amounts != null && state == 'pending')
            Text(payout < 0 ? t('You owe {payout} commission on cash', {'payout': formatLkr(-payout)}) : t('{payout} to be paid to you', {'payout': formatLkr(payout)}), style: context.text.bodySmall)
          else
            Text(t('Updated {updatedAt}', {'updatedAt': formatAgo(e.time('updatedAt')!, t)}), style: context.text.bodySmall),
          if (e.maybe('reference') != null) Text(t('Ref {reference}', {'reference': e.str('reference')}), style: context.text.bodySmall),
        ]),
      ]),
    );
  }
}
