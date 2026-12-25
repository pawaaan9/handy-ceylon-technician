import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../base/app.dart';
import '../base/format.dart';
import '../base/json.dart';
import '../base/labels.dart';
import '../base/theme.dart';
import '../base/translator.dart';
import '../widgets/ask.dart';
import '../widgets/basics.dart';
import '../widgets/media.dart';
import '../widgets/pages.dart';
import 'account.dart';
import 'chat.dart';

/// The parts of a request and a job that both people see, from either side.

String feeText(BuildContext context, int fee) => fee == 0 ? context.t('Free') : formatLkr(fee);

/// "Dec 28, 2026, Morning (8am – 12pm)"
String slotText(BuildContext context, Json? slot) =>
    slot == null ? '' : '${formatDay(slot.str('date'), context.app.lang)}, ${context.t(timeSlotLabels[slot.str('timeSlot')] ?? '')}';

String scheduleText(BuildContext context, Json? schedule) => switch (schedule?.str('kind')) {
      'asap' => context.t('As soon as possible'),
      'scheduled' => slotText(context, schedule),
      _ => context.t('Flexible — any convenient time'),
    };

String placeText(BuildContext context, Json item) => item.str('city').isEmpty ? context.t(item.str('district')) : '${item.str('city')}, ${context.t(item.str('district'))}';

/// Where to come and who to ask for, on lines of their own.
String addressText(Translator t, Json a) => [
      [a.str('houseOrBuilding'), a.str('street')].where((v) => v.isNotEmpty).join(', '),
      [a.str('city'), t(a.str('district')), a.str('postalCode')].where((v) => v.isNotEmpty).join(', '),
      a.str('directions'),
      [a.str('recipientName'), formatMobile(a.maybe('contactNumber'))].where((v) => v.isNotEmpty).join(' · '),
    ].where((v) => v.isNotEmpty).join('\n');

Future<void> callNumber(BuildContext context, String number) async {
  if (!await launchUrl(Uri(scheme: 'tel', path: number)) && context.mounted) say(context, formatMobile(number));
}

/// Where the job is and what happens next, with its steps as a bar.
class StageCard extends StatelessWidget {
  const StageCard({super.key, required this.booking});
  final Json booking;

  @override
  Widget build(BuildContext context) {
    final c = context.c, stage = booking.child('stage') ?? const {}, status = booking.str('status');
    final index = stage.whole('index'), count = stage.whole('count', 1), ended = status == 'completed';
    const white = Colors.white;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: status == 'cancelled' ? (context.isDark ? c.muted : c.navy) : c.brand, borderRadius: BorderRadius.circular(Corners.large)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(context.t(bookingStatusLabels[status] ?? ''), style: context.text.titleLarge!.copyWith(color: white))),
          if (status != 'cancelled') Text(context.t('Step {step} of {count}', {'step': index + 1, 'count': count}), style: context.text.bodySmall!.copyWith(color: white.withValues(alpha: 0.8))),
        ]),
        const SizedBox(height: 12),
        StepBar(count: count, done: ended ? count : index, half: status != 'cancelled', color: c.highlight, back: Colors.white24),
        const SizedBox(height: 12),
        Text(stage.str('next'), style: context.text.bodyMedium!.copyWith(color: white.withValues(alpha: 0.92))),
      ]),
    );
  }
}

/// A job in a list.
class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.booking, required this.onTap});
  final Json booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = booking.str('status'), stage = booking.child('stage') ?? const {}, total = booking.maybeWhole('agreedTotalLkr');
    final open = status != 'completed' && status != 'cancelled';
    return Panel(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(booking.str('title'), style: context.text.titleMedium)),
          const SizedBox(width: 10),
          Text(total != null ? formatLkr(total) : feeText(context, booking.whole('inspectionFeeLkr')), style: context.text.titleMedium),
        ]),
        Text('${context.t(booking.str('serviceName'))} · ${placeText(context, booking)}', style: context.text.bodySmall),
        gap12,
        if (open) ...[StepBar(count: stage.whole('count', 1), done: stage.whole('index'), half: true), gap12],
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Tag(context.t(bookingStatusLabels[status] ?? ''), tone: bookingStatusTones[status] ?? Tone.neutral),
          Text(context.t('Updated {updatedAt}', {'updatedAt': formatAgo(booking.time('updatedAt')!, context.app.t)}), style: context.text.bodySmall),
        ]),
      ]),
    );
  }
}

/// A visit as a small calendar leaf.
class DayLeaf extends StatelessWidget {
  const DayLeaf(this.day, {super.key});
  final String day;
  @override
  Widget build(BuildContext context) => Container(
        width: 56,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(color: context.c.sand, borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          FittedBox(child: Text(monthName(day, context.app.lang), style: context.text.labelSmall!.copyWith(color: toneOf(context, Tone.warning).text))),
          Text('${dateOf(day).day}', style: context.text.titleLarge!.copyWith(height: 1.2, color: toneOf(context, Tone.warning).text)),
        ]),
      );
}

/// An itemized price, with what it covers and why it changed.
class QuotationCard extends StatelessWidget {
  const QuotationCard({super.key, required this.quotation, this.actions, this.open = true});
  final Json quotation;
  final Widget? actions;

  /// Shows the items at once; older versions start folded.
  final bool open;

  @override
  Widget build(BuildContext context) {
    final q = quotation, c = context.c, t = context.app.t, status = q.str('status');
    final hours = q.maybeWhole('estimatedDurationHours'), fee = q.whole('inspectionFeeLkr'), online = q.str('mode') == 'quote_online';
    final difference = q.child('differences');
    final title = q.maybe('revisionOfQuotationId') != null
        ? t('Revised quotation (v{version})', {'version': q.whole('version')})
        : online
            ? t('Online quotation')
            : q.whole('version') > 1
                ? t('Quotation (revision {number})', {'number': q.whole('version')})
                : t('Quotation');
    final waiting = status == 'submitted';
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (q.maybe('revisionReason') != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: Note(q.str('revisionReason'), title: t('Why the price changed'), tone: Tone.warning)),
      if (difference != null) _changes(context, difference),
      Detail(t(online ? 'On-site findings' : 'Inspection findings'), q.maybe('inspectionFindings')),
      for (final line in q.list('lineItems'))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(line.str('description'), style: context.text.bodyLarge),
                Text('${t(lineKindLabels[line.str('kind')] ?? '')} · ${line.whole('quantity')} × ${formatLkr(line.whole('unitPriceLkr'))}', style: context.text.bodySmall),
              ]),
            ),
            const SizedBox(width: 14),
            Text(formatLkr(line.whole('amountLkr')), style: context.text.titleSmall),
          ]),
        ),
      const Divider(height: 22),
      if (q.whole('labourLkr') > 0) Row2(t('Labour'), formatLkr(q.whole('labourLkr'))),
      if (q.whole('materialsLkr') > 0) Row2(t('Materials'), formatLkr(q.whole('materialsLkr'))),
      if (q.whole('additionalLkr') > 0) Row2(t('Additional charges'), formatLkr(q.whole('additionalLkr'))),
      if (fee > 0) Row2(t(q.str('mode') == 'urgent' ? 'Inspection fee (agreed)' : 'Visit fee (agreed)'), formatLkr(fee)),
      Row2(t('Total price'), formatLkr(q.whole('totalLkr')), strong: true),
      gap8,
      if (hours != null) Detail(t('Estimated time'), t.n(hours, 'About {n} hour', 'About {n} hours')),
      Detail(t('Not included'), q.maybe('exclusions')),
      Detail(t('Based on'), q.maybe('assumptions')),
      Detail(t('Notes'), q.maybe('notes')),
      if (q.maybe('decisionReason') != null) Note(q.str('decisionReason'), title: t(status == 'revision_requested' ? 'Customer asked for a revision:' : "Customer's reason:"), tone: Tone.neutral, icon: LucideIcons.messageSquareQuote),
      if (actions != null) Padding(padding: const EdgeInsets.only(top: 16), child: actions),
    ]);
    final head = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text(title, style: context.text.titleMedium),
        Tag(t(quotationStatusLabels[status] ?? ''), tone: quotationStatusTones[status] ?? Tone.neutral),
      ]),
      const SizedBox(height: 3),
      Text('${formatDateTime(q.time('createdAt')!, t.lang)}${waiting ? t(' · valid until {validUntil}', {'validUntil': formatDate(q.time('validUntil')!, t.lang)}) : ''}', style: context.text.bodySmall),
    ]);
    return Panel(
      selected: false,
      padding: EdgeInsets.zero,
      child: open
          ? Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, const Divider(height: 28), body]))
          : Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                iconColor: c.mutedForeground,
                title: head,
                subtitle: Text(formatLkr(q.whole('totalLkr')), style: context.text.titleSmall),
                children: [body],
              ),
            ),
    );
  }

  Widget _changes(BuildContext context, Json d) {
    final t = context.app.t, change = d.whole('totalChangeLkr');
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${t('Change from the accepted quotation: ')}${change > 0 ? '+' : ''}${formatLkr(change)}', style: context.text.titleSmall!.copyWith(color: change > 0 ? context.c.urgent : context.c.success)),
        for (final l in d.list('added')) Text(t('Added: {description} ({amount})', {'description': l.str('description'), 'amount': formatLkr(l.whole('amountLkr'))}), style: context.text.bodyMedium),
        for (final l in d.list('removed')) Text(t('Removed: {description} ({amount})', {'description': l.str('description'), 'amount': formatLkr(l.whole('amountLkr'))}), style: context.text.bodyMedium),
        for (final l in d.list('changed'))
          Text(t('Changed: {description} ({before} → {after})', {'description': l.str('description'), 'before': formatLkr(l.whole('beforeLkr')), 'after': formatLkr(l.whole('afterLkr'))}), style: context.text.bodyMedium),
      ]),
    );
  }
}

/// Leaving a job, and what that means for the fee. A technician who leaves before arriving gives the request back.
class CancelJob extends StatelessWidget {
  const CancelJob({super.key, required this.booking});
  final Json booking;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, outcome = booking.child('allowed')!.child('cancel')!, reopens = outcome.flag('reopensRequest');
    return HandyButton(
      t(reopens ? 'Withdraw from job' : 'Cancel job'),
      look: Look.danger,
      onPressed: () => ask(
        context,
        title: t(reopens ? 'Withdraw from this job?' : 'Cancel this job?'),
        intro: [
          t(reopens ? 'The request reopens so another available technician can accept it.' : "This closes the job and its request. It can't be undone."),
          if (outcome.flag('inspectionFeeDue')) t('The inspection has been done, so the agreed inspection fee of {inspectionFee} is still due.', {'inspectionFee': formatLkr(booking.whole('inspectionFeeLkr'))}),
        ].join('\n\n'),
        asks: [Ask('reason', t('Reason'), kind: AskKind.area, max: 300)],
        action: 'cancelBooking',
        values: {'bookingId': booking.str('id')},
        submit: t(reopens ? 'Withdraw from job' : 'Cancel job'),
        look: Look.danger,
      ),
    );
  }
}

/// The booked time, and asking the other person to move it.
class VisitCard extends StatelessWidget {
  const VisitCard({super.key, required this.booking});
  final Json booking;

  /// An urgent job has an arrival estimate and no booked time.
  static bool fits(Json booking) => booking.child('scheduledVisit') != null || booking.list('reschedules').isNotEmpty || (booking.child('allowed') ?? const {}).flag('requestReschedule');

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = app.t, may = booking.child('allowed') ?? const {};
    final visit = booking.child('scheduledVisit'), moves = booking.list('reschedules');
    final pending = moves.where((m) => m.str('status') == 'pending').firstOrNull;
    final past = [for (final m in moves) if (m.str('status') != 'pending') m];
    final values = {'bookingId': booking.str('id')};
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (visit != null) ...[DayLeaf(visit.str('date')), const SizedBox(width: 14)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('Visit time'), style: context.text.bodySmall),
              Text(visit == null ? t('No visit time is booked yet') : t(weekdayLabels[weekdayOf(visit.str('date'))]!), style: context.text.titleMedium),
              if (visit != null) Text(t(timeSlotLabels[visit.str('timeSlot')] ?? ''), style: context.text.bodyMedium),
            ]),
          ),
        ]),
        if (pending != null) ...[
          gap16,
          Note(
            '${slotText(context, pending.child('to'))}\n“${pending.str('reason')}”',
            title: may.maybe('withdrawRescheduleId') != null
                ? t('You asked to move the visit — waiting for {other}', {'other': t(app.isCustomer ? 'the technician' : 'the customer')})
                : t('{value} asked to move the visit', {'value': t(pending.str('requestedBy') == 'customer' ? 'The customer' : 'The technician')}),
            tone: Tone.warning,
            icon: LucideIcons.calendarClock,
          ),
          gap12,
          if (may.maybe('respondRescheduleId') != null)
            Row(children: [
              Expanded(child: ActButton(t('Keep current time'), look: Look.outline, act: () => perform(context, 'respondReschedule', {...values, 'rescheduleId': may.str('respondRescheduleId'), 'decision': 'decline', 'note': ''}))),
              const SizedBox(width: 10),
              Expanded(child: ActButton(t('Approve new time'), act: () => perform(context, 'respondReschedule', {...values, 'rescheduleId': may.str('respondRescheduleId'), 'decision': 'approve', 'note': ''}))),
            ])
          else if (may.maybe('withdrawRescheduleId') != null)
            ActButton(t('Withdraw request'), look: Look.outline, act: () => perform(context, 'withdrawReschedule', {...values, 'rescheduleId': may.str('withdrawRescheduleId')})),
        ],
        if (may.flag('requestReschedule')) ...[
          gap12,
          HandyButton(
            t(visit == null ? 'Propose a visit time' : 'Ask to move the visit'),
            look: Look.soft,
            icon: LucideIcons.calendarClock,
            onPressed: () => ask(
              context,
              title: t(visit == null ? 'Propose a visit time' : 'Ask to move the visit'),
              intro: t(app.isCustomer ? 'The technician approves or keeps the current time. Until then, the current time stands.' : 'Only times within your working hours are accepted. The customer approves or keeps the current time.'),
              asks: [Ask('to', t('New date'), kind: AskKind.slot), Ask('reason', t('Why?'), kind: AskKind.area, max: 300)],
              action: 'requestReschedule',
              values: values,
              submit: t('Send request'),
            ),
          ),
        ],
        if (past.isNotEmpty)
          Fold(
            title: t('Earlier requests'),
            children: [for (final m in past) Row2('${slotText(context, m.child('to'))}${m.maybe('responseNote') == null ? '' : ' “${m.str('responseNote')}”'}', t(rescheduleStatusLabels[m.str('status')] ?? ''))],
          ),
      ]),
    );
  }
}

/// Something that opens when tapped.
class Fold extends StatelessWidget {
  const Fold({super.key, required this.title, required this.children, this.open = false});
  final String title;
  final List<Widget> children;
  final bool open;

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: open,
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          iconColor: context.c.mutedForeground,
          title: Text(title, style: context.text.titleMedium),
          children: children,
        ),
      );
}

/// The technician's requests to confirm the work, with photos from before and after.
class CompletionCard extends StatelessWidget {
  const CompletionCard({super.key, required this.completion});
  final Json completion;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, c = completion, status = c.str('status');
    List<Json> photos(String kind) => [for (final p in c.list('photos')) if (p.str('kind') == kind) p];
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(c.whole('number') > 1 ? t('Request {number}', {'number': c.whole('number')}) : t('Completion request'), style: context.text.titleMedium),
          Tag(t(completionStatusLabels[status] ?? ''), tone: switch (status) { 'waiting' => Tone.warning, 'accepted' => Tone.success, 'disputed' => Tone.danger, _ => Tone.neutral }),
        ]),
        Text(formatDateTime(c.time('requestedAt')!, t.lang), style: context.text.bodySmall),
        gap12,
        Text(c.str('notes'), style: context.text.bodyLarge),
        for (final (kind, label) in const [('before', 'Before'), ('after', 'After')])
          if (photos(kind).isNotEmpty) ...[gap12, Text(t(label), style: context.text.titleSmall), gap8, FilesView(photos(kind), size: 84)],
        if (c.maybe('decisionNote') != null) ...[gap12, Note(c.str('decisionNote'), tone: Tone.neutral, icon: LucideIcons.messageSquareQuote)],
      ]),
    );
  }
}

/// What the job costs, what has been paid and what's left.
class MoneyCard extends StatelessWidget {
  const MoneyCard({super.key, required this.payment, this.actions});
  final Json payment;

  /// What this person can do about it.
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final p = payment, t = context.app.t, balance = p.whole('balanceLkr'), running = p.str('status') == 'awaiting_completion';
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('Payment'), style: context.text.titleMedium)),
          Tag(t(accountStatusLabels[p.str('status')] ?? ''), tone: accountStatusTones[p.str('status')] ?? Tone.neutral),
        ]),
        if (p.str('environment') != 'live' && ((p.child('online') ?? const {}).flag('available') || p.whole('paidOnlineLkr') > 0)) Padding(padding: const EdgeInsets.only(top: 12), child: Note('${t(p.str('environment') == 'sandbox' ? 'PayHere sandbox.' : 'Test mode.')} ${t('No real money moves.')}', tone: Tone.warning)),
        gap12,
        for (final line in p.list('lines')) Row2(line.str('label'), formatLkr(line.whole('amountLkr'))),
        const Divider(height: 18),
        Row2(t(running ? 'Expected total' : 'Total'), formatLkr(p.whole('totalLkr')), strong: true),
        if (p.whole('paidOnlineLkr') > 0) Row2(t('Paid online'), formatLkr(p.whole('paidOnlineLkr'))),
        if (p.whole('paidCashLkr') > 0) Row2(t('Paid in cash'), formatLkr(p.whole('paidCashLkr'))),
        if (p.whole('refundedLkr') > 0) Row2(t('Refunded'), formatLkr(p.whole('refundedLkr'))),
        if (p.whole('chargedBackLkr') > 0) Row2(t('Reversed by the bank'), formatLkr(p.whole('chargedBackLkr'))),
        if (balance != 0 && !running) Row2(t(balance > 0 ? 'Left to pay' : 'Refund owed'), formatLkr(balance.abs()), strong: true, color: balance > 0 ? context.c.urgent : context.c.success),
        if (actions != null) actions!,
        if (p.list('refunds').isNotEmpty)
          Fold(title: t('Refunds'), children: [
            for (final r in p.list('refunds'))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(r.maybeWhole('amountLkr') == null ? t('Refund request') : t('Refund of {amount}', {'amount': formatLkr(r.whole('amountLkr'))}), style: context.text.titleSmall)),
                    Tag(t(refundStatusLabels[r.str('status')] ?? '')),
                  ]),
                  Text(r.str('reason'), style: context.text.bodyMedium),
                  if (r.maybe('decisionReason') != null) Text(t('Handy Ceylon: {decisionReason}', {'decisionReason': r.str('decisionReason')}), style: context.text.bodySmall),
                ]),
              ),
          ]),
        if (p.list('ledger').isNotEmpty)
          Fold(title: t('Transaction history'), children: [
            for (final e in p.list('ledger'))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t(ledgerLabels[e.str('type')] ?? ''), style: context.text.titleSmall),
                      Text([formatDateTime(e.time('at')!, t.lang), if (e.maybe('reference') != null) e.str('reference')].join(' · '), style: context.text.bodySmall),
                      if (e.maybe('note') != null) Text(e.str('note'), style: context.text.bodySmall),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Text(formatLkr(e.whole('amountLkr')), style: context.text.titleSmall),
                ]),
              ),
          ]),
      ]),
    );
  }
}

/// What happened on this job, step by step.
class HistoryFold extends StatelessWidget {
  const HistoryFold({super.key, required this.booking});
  final Json booking;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t;
    const roles = {'customer': 'the customer', 'technician': 'the technician', 'admin': 'Handy Ceylon', 'system': 'Handy Ceylon'};
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Fold(title: t('Job history'), children: [
        for (final h in booking.list('history'))
          TimeLine(title: t(bookingStatusLabels[h.str('to')] ?? ''), detail: '${formatDateTime(h.time('at')!, t.lang)} · ${t('by {role}', {'role': t(roles[h.str('actorRole')] ?? '')})}', body: h.maybe('note')),
      ]),
    );
  }
}

class TimeLine extends StatelessWidget {
  const TimeLine({super.key, required this.title, required this.detail, this.body});
  final String title, detail;
  final String? body;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 6, right: 14), decoration: BoxDecoration(color: context.c.primary, shape: BoxShape.circle)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.text.titleSmall),
              if (body != null) Text(body!, style: context.text.bodyMedium),
              Text(detail, style: context.text.bodySmall),
            ]),
          ),
        ]),
      );
}

/// Notifications about one request.
class UpdatesFold extends StatelessWidget {
  const UpdatesFold({super.key, required this.updates});
  final List<Json> updates;

  @override
  Widget build(BuildContext context) => updates.isEmpty
      ? const SizedBox.shrink()
      : Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Fold(title: context.t('Updates'), children: [for (final u in updates) TimeLine(title: u.str('title'), body: u.maybe('body'), detail: formatDateTime(u.time('createdAt')!, context.app.lang))]),
        );
}

/// The files that came with a request.
class RequestMedia extends StatelessWidget {
  const RequestMedia({super.key, required this.files});
  final List<Json> files;

  @override
  Widget build(BuildContext context) {
    final photos = [for (final f in files) if (f.str('kind') == 'image' && f.maybe('url') != null) f.str('url')];
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final f in files)
        if (f.maybe('url') == null)
          Semantics(
            label: context.t('Unavailable'),
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: context.c.muted, borderRadius: BorderRadius.circular(14)),
              child: Icon(LucideIcons.imageOff, color: context.c.mutedForeground),
            ),
          )
        else if (f.str('kind') == 'image')
          Picture(f.str('url'), name: f.str('name'), gallery: photos)
        else
          Semantics(
            button: true,
            label: context.t('Video'),
            child: Material(
              color: context.c.navy,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: () => launchUrl(Uri.parse(f.str('url')), mode: LaunchMode.inAppBrowserView), child: const SizedBox.square(dimension: 96, child: Icon(LucideIcons.circlePlay, color: Colors.white, size: 34))),
            ),
          ),
    ]);
  }
}

/// A reported problem, from its first words to its outcome. Customers see their own; a technician sees one about finished work.
class CaseThread extends StatelessWidget {
  const CaseThread({super.key, required this.report});
  final Json report;

  @override
  Widget build(BuildContext context) {
    final r = report, t = context.app.t, may = r.child('allowed') ?? const {};
    const names = {'you': 'You', 'customer': 'The customer', 'technician': 'The technician', 'support': 'Handy Ceylon'};
    // The first thing that happened is usually the report itself, already shown at the top.
    final events = r.list('events'), opening = events.isNotEmpty && events.first.maybe('body') == r.str('description') ? events.first : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(t(r.str('kind') == 'completion_dispute' ? 'Problem with the finished work' : supportCategories[r.str('category')] ?? ''), style: context.text.titleMedium)),
            Tag(t(caseStatusLabels[r.str('status')] ?? ''), tone: caseStatusTones[r.str('status')] ?? Tone.neutral),
          ]),
          Text(formatDateTime(r.time('createdAt')!, t.lang), style: context.text.bodySmall),
          gap12,
          Text(r.str('description'), style: context.text.bodyLarge),
          if (opening != null && opening.list('attachments').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: FilesView(opening.list('attachments'))),
        ]),
      ),
      if (r.maybe('resolution') != null) ...[gap12, Note(r.str('resolutionNote'), title: t(caseResolutions[r.str('resolution')] ?? ''), tone: Tone.success)],
      gap12,
      for (final e in events)
        if (e != opening && (e.maybe('body') != null || e.list('attachments').isNotEmpty))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              color: e.str('by') == 'you' ? context.c.accent : null,
              outlined: e.str('by') != 'you',
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${t(names[e.str('by')] ?? '')} · ${formatDateTime(e.time('at')!, t.lang)}', style: context.text.bodySmall),
                gap4,
                if (e.maybe('body') != null) Text(e.str('body'), style: context.text.bodyLarge),
                if (e.list('attachments').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: FilesView(e.list('attachments'))),
              ]),
            ),
          ),
      if (may.flag('reply'))
        HandyButton(
          t('Add a message'),
          icon: LucideIcons.messageSquarePlus,
          look: Look.soft,
          onPressed: () => ask(
            context,
            title: t('Add a message'),
            asks: [
              Ask('body', t('Message'), kind: AskKind.area, max: 2000),
              Ask('attachments', t('Photos or PDFs (optional)'), kind: AskKind.files, folder: (uid, key) => 'evidenceDrafts/$uid/$key'),
            ],
            action: 'replyToCase',
            values: {'caseId': r.str('id')},
            keyed: true,
            submit: t('Send'),
          ),
        ),
    ]);
  }
}

/// One customer's review, as everyone sees it.
class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.review});
  final Json review;

  @override
  Widget build(BuildContext context) {
    final r = review, t = context.app.t;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(r.str('customerFirstName'), style: context.text.titleMedium)),
          Stars(r.whole('rating')),
        ]),
        Text('${t(r.str('serviceName'))} · ${formatDate(r.time('createdAt')!, t.lang)}${r.flag('edited') ? t(' · edited') : ''}', style: context.text.bodySmall),
        if (r.maybe('comment') != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(r.str('comment'), style: context.text.bodyLarge)),
        if (r.flag('reported'))
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(t('You reported this review.'), style: context.text.bodySmall))
        else
          TextLink(
            t('Report#action'),
            icon: LucideIcons.flag,
            color: context.c.mutedForeground,
            onTap: () => ask(
              context,
              title: t('Report this review'),
              intro: t("Handy Ceylon checks reported reviews. A review stays up if it's an honest account, even a critical one."),
              asks: [
                Ask('reason', t("What's wrong with it?"), kind: AskKind.pick, choices: [for (final e in reviewReports.entries) (value: e.key, label: t(e.value))]),
                Ask('details', t('Details (optional)'), kind: AskKind.area, max: 500),
              ],
              action: 'reportReview',
              values: {'reviewId': r.str('id')},
              submit: t('Send report'),
            ),
          ),
      ]),
    );
  }
}

/// The average with how many gave each number of stars.
class RatingSummary extends StatelessWidget {
  const RatingSummary({super.key, required this.rating});
  final Json rating;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, count = rating.whole('count'), by = [for (final n in rating['counts'] is List ? rating['counts'] as List : const []) if (n is num) n.round()];
    return Row(children: [
      Column(children: [
        Text(rating.number('average').toStringAsFixed(1), style: context.text.displaySmall),
        Stars(rating.number('average').round()),
        gap4,
        Text(t.n(count, '{n} review', '{n} reviews'), style: context.text.bodySmall),
      ]),
      if (by.length == 5) ...[
        const SizedBox(width: 24),
        Expanded(
          child: Column(children: [
            for (var i = 5; i >= 1; i--)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.5),
                child: Row(children: [
                  SizedBox(width: 14, child: Text('$i', style: context.text.bodySmall)),
                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: count == 0 ? 0 : by[i - 1] / count, minHeight: 7, color: context.c.star, backgroundColor: context.c.muted))),
                  SizedBox(width: 26, child: Text('${by[i - 1]}', textAlign: TextAlign.end, style: context.text.bodySmall)),
                ]),
              ),
          ]),
        ),
      ],
    ]);
  }
}

/// Opens the conversation about a job, or nothing when there isn't one yet.
class ChatLine extends StatelessWidget {
  const ChatLine({super.key, required this.conversationId, required this.label});
  final String? conversationId;
  final String label;

  @override
  Widget build(BuildContext context) => conversationId == null
      ? const SizedBox.shrink()
      : HandyButton(label, look: Look.outline, icon: LucideIcons.messageCircle, onPressed: () => open(context, ChatScreen(id: conversationId!)));
}

/// The round "bell" and photo at the top of the first tab.
class TopIcons extends StatelessWidget {
  const TopIcons({super.key, required this.onPhoto});
  final VoidCallback onPhoto;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      RoundButton(LucideIcons.bell, front: Colors.white, dot: app.unread > 0, label: app.unread > 0 ? context.tn(app.unread, '{n} unread notification', '{n} unread notifications') : context.t('Notifications'), onPressed: () => open(context, const NotificationsScreen())),
      const SizedBox(width: 6),
      Semantics(button: true, label: context.t('Account'), child: GestureDetector(onTap: onPhoto, child: Avatar(name: app.user.str('displayName'), photo: app.user.maybe('photoURL'), size: 46, ring: context.c.highlight))),
    ]);
  }
}

/// Days of the week, short: "Mon, Tue, Sat".
String daysText(Translator t, List<String> days) => [for (final d in weekdays) if (days.contains(d)) t(shortWeekdayLabels[d]!)].join(', ');
