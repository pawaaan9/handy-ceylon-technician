import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';
import 'package:url_launcher/url_launcher.dart';

import 'form.dart';
import 'quotation.dart';

/// A job from the technician's side: the next step is always the button at the bottom.
class JobScreen extends StatelessWidget {
  const JobScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => Loaded(
        screen: 'technician/job',
        params: {'id': id},
        frame: (context, state) => SubPage(title: context.t('Job'), body: state),
        builder: (context, data, refresh) => _JobPage((data as Map).cast<String, dynamic>(), refresh),
      );
}

class _JobPage extends StatelessWidget {
  const _JobPage(this.data, this.refresh);
  final Json data;
  final Future<void> Function() refresh;

  static const _stepLabels = {'confirm_visit': 'Confirm visit', 'start_travel': "I'm on my way", 'arrive': "I've arrived", 'start_work': 'Start work'};
  static const _stepIcons = {'confirm_visit': LucideIcons.calendarCheck, 'start_travel': LucideIcons.navigation, 'arrive': LucideIcons.mapPinCheck, 'start_work': LucideIcons.hammer};

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, b = data.child('booking')!, may = b.child('allowed') ?? const {}, status = b.str('status');
    final request = data.child('request'), payment = data.child('payment'), dispute = data.child('dispute');
    final quotations = b.list('quotations'), completions = b.list('completions'), chat = b.maybe('conversationId');
    final money = payment == null ? Note(t("Payment details couldn't load. Refresh to try again."), tone: Tone.warning) : MoneyCard(payment: payment, actions: _Money(payment: payment));
    // Once the work is done, being paid is what's left.
    final paying = status == 'completed' && (payment?.child('payable') != null || payment?.child('pendingCash') != null);
    final latest = completions.firstOrNull;
    final sections = <Widget>[
      StageCard(booking: b),
      if (b.child('cancellation') != null) _cancelled(context, b),
      if (status == 'technician_assigned' && b.str('mode') == 'urgent') Note(t('The customer has been shown your inspection fee and arrival time. Wait for them to confirm the visit before travelling.'), title: t('You got the job'), tone: Tone.success),
      if (status == 'confirmed' && b.str('mode') == 'quote_online') Note(t('If the site differs from the description, send a revised quotation with the reason before doing any extra paid work. The customer must approve it.'), title: t('Price agreed for the quoted scope')),
      if (paying) money,
      if (dispute != null) ...[
        Text(t('What the customer reported'), style: context.text.titleLarge),
        CaseThread(report: dispute),
      ],
      if (request?.child('address') != null) _Customer(request: request!, chat: chat),
      if (request != null) _problem(context, request),
      if (VisitCard.fits(b)) VisitCard(booking: b),
      if (latest != null) CompletionCard(completion: latest),
      if (may.maybe('withdrawCompletionId') != null)
        HandyButton(
          t("I'm still working on it"),
          look: Look.outline,
          onPressed: () => ask(
            context,
            title: t('Take back the completion request'),
            intro: t("The job goes back to work in progress. Ask again when it's finished, or send a revised quotation if the scope changed."),
            action: 'withdrawCompletion',
            values: {'bookingId': b.str('id'), 'completionId': may.str('withdrawCompletionId')},
            submit: t('Take the request back'),
          ),
        ),
      if (completions.length > 1) Panel(padding: const EdgeInsets.symmetric(horizontal: 16), child: Fold(title: t('Earlier requests'), children: [for (final c in completions.skip(1)) Padding(padding: const EdgeInsets.only(bottom: 10), child: CompletionCard(completion: c))])),
      for (final (i, q) in quotations.indexed) QuotationCard(quotation: q, open: i == 0 && status != 'completed' && status != 'cancelled'),
      if (may.flag('submitQuotation') && may.flag('quotationIsPriceChange'))
        HandyButton(t('Scope or price changed? Send a revised quotation'), look: Look.outline, icon: LucideIcons.filePen, onPressed: () => open(context, SiteQuotationForm(booking: b), modal: true)),
      if (!paying) money,
      _facts(context, b),
      HistoryFold(booking: b),
      if (may.child('cancel') != null) CancelJob(booking: b),
    ];
    return SubPage(
      title: b.str('title'),
      subtitle: '${t(b.str('serviceName'))} · ${placeText(context, b)}',
      actions: [if (chat != null) RoundButton(LucideIcons.messageCircle, label: t('Messages'), dot: context.app.hasUnread(chat), onPressed: () => open(context, ChatScreen(id: chat)))],
      bottom: _next(context, b, may),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 18, 20, 36), children: [
          Centered(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final s in sections) Padding(padding: const EdgeInsets.only(bottom: 14), child: s)])),
        ]),
      ),
    );
  }

  Widget? _next(BuildContext context, Json b, Json may) {
    final t = context.app.t, step = may.strings('steps').firstOrNull;
    if (step != null) return BottomBar(child: ActButton(t(_stepLabels[step] ?? step), icon: _stepIcons[step], act: () => perform(context, 'bookingStep', {'bookingId': b.str('id'), 'step': step})));
    if (may.flag('submitQuotation') && !may.flag('quotationIsPriceChange')) {
      return BottomBar(child: HandyButton(t(b.list('quotations').isEmpty ? 'Write the quotation' : 'Write a revised quotation'), icon: LucideIcons.filePen, onPressed: () => open(context, SiteQuotationForm(booking: b), modal: true)));
    }
    if (may.flag('requestCompletion')) {
      return BottomBar(child: HandyButton(t(b.str('status') == 'completion_disputed' ? "I've put it right" : "I've finished the work"), icon: LucideIcons.circleCheckBig, onPressed: () => open(context, CompletionForm(booking: b), modal: true)));
    }
    return null;
  }

  Widget _cancelled(BuildContext context, Json b) {
    final t = context.app.t, c = b.child('cancellation')!;
    const roles = {'customer': 'the customer', 'technician': 'you', 'admin': 'Handy Ceylon'};
    return Note(
      [c.str('reason'), if (c.flag('inspectionFeeDue')) t('The agreed {visitFeeLabel} of {inspectionFee} is due.', {'visitFeeLabel': t('Visit fee').toLowerCase(), 'inspectionFee': formatLkr(b.whole('inspectionFeeLkr'))})].join('\n'),
      title: t('Cancelled by {role}', {'role': t(roles[c.str('by')] ?? '')}),
      tone: Tone.neutral,
      icon: LucideIcons.circleX,
    );
  }

  Widget _problem(BuildContext context, Json r) {
    final t = context.app.t;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('The problem'), style: context.text.titleMedium)),
          Tag(t(urgencyLabels[r.str('urgency')] ?? ''), tone: urgencyTones[r.str('urgency')] ?? Tone.neutral),
        ]),
        gap8,
        Text(r.str('description'), style: context.text.bodyLarge),
        gap12,
        Detail(t('Measurements'), r.maybe('measurements')),
        Detail(t('Site details'), r.maybe('siteConditions')),
        if (r.list('attachments').isNotEmpty) RequestMedia(files: r.list('attachments')),
      ]),
    );
  }

  Widget _facts(BuildContext context, Json b) {
    final t = context.app.t, total = b.maybeWhole('agreedTotalLkr'), eta = b.maybeWhole('etaMinutes');
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('Details'), style: context.text.titleMedium),
        gap4,
        if (b.str('mode') != 'quote_online') Row2(t(b.str('mode') == 'urgent' ? 'Inspection fee' : 'Visit fee'), feeText(context, b.whole('inspectionFeeLkr'))),
        if (total != null) Row2(t('Agreed price'), formatLkr(total)),
        if (eta != null && b.maybe('arrivedAt') == null) Row2(t('Arrival estimate'), t('About {etaMinutes} minutes after confirming', {'etaMinutes': eta})),
        Row2(t('Booking type'), t(modeLabels[b.str('mode')] ?? '')),
      ]),
    );
  }
}

/// Who to visit and where: shown only to the technician who has the job.
class _Customer extends StatelessWidget {
  const _Customer({required this.request, required this.chat});
  final Json request;
  final String? chat;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, a = request.child('address')!, phone = a.maybe('contactNumber'), at = a.child('location');
    final where = at == null ? [a.str('houseOrBuilding'), a.str('street'), a.str('city'), a.str('district'), 'Sri Lanka'].where((v) => v.isNotEmpty).join(', ') : '${at.number('lat')},${at.number('lng')}';
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Avatar(name: a.str('recipientName'), size: 46),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('Customer'), style: context.text.bodySmall),
              Text(a.str('recipientName'), style: context.text.titleMedium),
            ]),
          ),
        ]),
        gap12,
        IconLine(
          LucideIcons.mapPin,
          [
            [a.str('houseOrBuilding'), a.str('street')].where((v) => v.isNotEmpty).join(', '),
            [a.str('city'), t(a.str('district')), a.str('postalCode')].where((v) => v.isNotEmpty).join(', '),
          ].join('\n'),
          color: context.c.foreground,
        ),
        if (a.maybe('directions') != null) IconLine(LucideIcons.signpost, a.str('directions')),
        if (request.maybe('accessInstructions') != null) IconLine(LucideIcons.keyRound, request.str('accessInstructions')),
        if (phone != null) IconLine(LucideIcons.phone, formatMobile(phone), color: context.c.foreground),
        gap12,
        Row(children: [
          if (phone != null) ...[SquareButton(LucideIcons.phone, label: t('Call'), onPressed: () => callNumber(context, phone)), const SizedBox(width: 10)],
          if (chat != null) ...[SquareButton(LucideIcons.messageCircle, label: t('Message'), onPressed: () => open(context, ChatScreen(id: chat!))), const SizedBox(width: 10)],
          Expanded(
            child: HandyButton(
              t('Directions'),
              look: Look.soft,
              icon: LucideIcons.navigation,
              onPressed: () => launchUrl(Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': where}), mode: LaunchMode.externalApplication),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Cash handed over at the job, and the technician's share.
class _Money extends StatelessWidget {
  const _Money({required this.payment});
  final Json payment;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, cash = payment.child('pendingCash'), due = payment.child('payable'), s = payment.child('settlement'), id = payment.str('bookingId');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (cash != null) ...[
        gap12,
        Note(t('You reported {amount} in cash. It counts once the customer confirms.', {'amount': formatLkr(cash.whole('amountLkr'))}), tone: Tone.warning, icon: LucideIcons.banknote),
        gap8,
        HandyButton(
          t('Take this back'),
          look: Look.outline,
          onPressed: () => ask(context, title: t('Take back the cash report'), action: 'respondCash', values: {'bookingId': id, 'reportId': cash.str('id'), 'decision': 'withdraw', 'note': ''}, submit: t('Remove cash report')),
        ),
      ] else if (due != null) ...[
        gap12,
        HandyButton(
          t('I was paid in cash'),
          look: Look.soft,
          icon: LucideIcons.banknote,
          onPressed: () => ask(
            context,
            title: t('Report a cash payment'),
            intro: t('Up to {amount} is payable now. The customer has to confirm it.', {'amount': formatLkr(due.whole('amountLkr'))}),
            asks: [Ask('amountLkr', t('Cash received (LKR)'), kind: AskKind.whole, initial: due.whole('amountLkr'))],
            action: 'reportCash',
            values: {'bookingId': id},
            submit: t('Report cash payment'),
          ),
        ),
      ],
      if (s != null && !(payment.str('status') == 'void' && s.child('amounts') == null)) _share(context, s),
    ]);
  }

  Widget _share(BuildContext context, Json s) {
    final t = context.app.t, state = s.str('state'), amounts = s.child('amounts'), payout = amounts?.whole('payoutLkr') ?? 0, settled = state == 'settled';
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: context.c.accent, borderRadius: BorderRadius.circular(Corners.medium)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('Your share'), style: context.text.titleMedium)),
          Tag(t(settlementLabels[state] ?? ''), tone: settlementTones[state] ?? Tone.neutral),
        ]),
        if (amounts == null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(t(state == 'commission_unset' ? "The share can't be worked out until Handy Ceylon sets its commission." : 'Worked out once the customer has paid in full and nothing is in dispute.'), style: context.text.bodySmall),
          )
        else ...[
          gap4,
          Row2(t('Collected from the customer'), formatLkr(amounts.whole('collectedLkr'))),
          Row2(t('Handy Ceylon commission'), formatLkr(amounts.whole('commissionLkr'))),
          Row2(t('Your share'), formatLkr(amounts.whole('technicianShareLkr')), strong: true),
          Row2(t(payout >= 0 ? (settled ? 'Paid to you' : 'Handy Ceylon to pay') : (settled ? 'Commission received on cash' : 'Commission owed on cash')), formatLkr(payout.abs())),
        ],
        if (s.maybe('reference') != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(t('Reference: {reference}', {'reference': s.str('reference')}), style: context.text.bodySmall)),
        if (s.flag('changedSince')) Padding(padding: const EdgeInsets.only(top: 6), child: Text(t('A refund or reversal happened after this was settled.'), style: context.text.bodySmall!.copyWith(color: context.c.destructive))),
      ]),
    );
  }
}

/// Asking the customer to confirm the work, with photos from before and after.
class CompletionForm extends StatefulWidget {
  const CompletionForm({super.key, required this.booking});
  final Json booking;
  @override
  State<CompletionForm> createState() => _CompletionFormState();
}

class _CompletionFormState extends State<CompletionForm> {
  static const _perKind = 4;
  final _key = newKey(), _notes = TextEditingController();
  late final HandyApp _app = context.appNow;
  late final _before = _uploads(), _after = _uploads();

  Uploads _uploads() => Uploads(backend: _app.backend, folder: () => 'evidenceDrafts/${_app.backend.uid}/$_key', max: _perKind, allowed: Allowed.photos);

  @override
  void dispose() {
    _notes.dispose();
    _before.dispose();
    _after.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, again = widget.booking.str('status') == 'completion_disputed';
    List<Json> photos(Uploads from, String kind) => [for (final f in from.values) {'storagePath': f['storagePath'], 'name': f['name'], 'kind': kind}];
    return FormScreen(
      title: t('Ask the customer to confirm'),
      intro: t("They check the work and confirm it's finished, or tell you what isn't right."),
      action: 'requestCompletion',
      values: () => {'bookingId': widget.booking.str('id'), 'submissionKey': _key, 'notes': _notes.text, 'photos': [...photos(_before, 'before'), ...photos(_after, 'after')]},
      check: () {
        if (_before.busy || _after.busy) return t('Wait for your files to finish uploading.');
        return _before.failed || _after.failed ? t("Some files didn't upload. Try them again or remove them.") : null;
      },
      submit: t('Ask the customer to confirm'),
      fields: (context, error) => [
        HandyField(label: t(again ? 'What did you put right?' : 'What did you do?'), controller: _notes, error: error('notes'), lines: 4, max: 2000, example: t('e.g. Replaced the cracked elbow joint and resealed both taps. Tested for 15 minutes with no leaks.')),
        for (final (label, uploads) in [('Before', _before), ('After', _after)])
          Labelled(label: '${t(label)} ${t('(optional, up to {PER_KIND})', {'PER_KIND': _perKind})}', error: label == 'Before' ? error('photos') : null, child: UploadTiles(uploads: uploads)),
      ],
    );
  }
}
