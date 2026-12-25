import 'dart:async';

import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'form.dart';
import 'job.dart';
import 'quotation.dart';

const maxFeeLkr = 25000;

/// One request: what is wanted, and the technician's answer to it.
class RequestScreen extends StatelessWidget {
  const RequestScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => ReadPage(
        title: context.t('Request'),
        screen: 'technician/request',
        params: {'id': id},
        actions: (context, r) => [
          if (r.maybe('conversationId') != null) RoundButton(LucideIcons.messageCircle, label: context.t('Messages'), dot: context.app.hasUnread(r.str('conversationId')), onPressed: () => open(context, ChatScreen(id: r.str('conversationId')))),
        ],
        bottom: (context, r) => _Request(r).answer(context),
        builder: (context, r) => _Request(r).page(context),
      );
}

/// An urgent request. The website sends no more about one than its line in the list, so it is shown from that.
class UrgentScreen extends StatelessWidget {
  const UrgentScreen({super.key, required this.request, required this.technician});
  final Json request;

  /// Whether this technician can take urgent jobs now, and why not.
  final Json? technician;

  @override
  Widget build(BuildContext context) {
    final files = request.whole('attachmentCount');
    final shown = _Request({
      ...request,
      'status': 'open',
      'blockedReason': (technician ?? const {}).flag('canAcceptUrgent') ? null : technician?.maybe('blockedReason'),
      'suggestedVisitFeeLkr': technician?.maybeWhole('baseVisitFeeLkr'),
      'measurements': null, 'siteConditions': null, 'attachments': null, 'myOffer': null, 'myQuotations': null, 'conversationId': null, 'bookingId': null,
    });
    return SubPage(
      title: context.t('Get Help Now'),
      bottom: shown.answer(context),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 36), children: [
        Centered(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ...shown.page(context),
            if (files > 0) ...[gap12, Text(context.tn(files, 'The customer attached {n} file. You can open it once you have the job.', 'The customer attached {n} files. You can open them once you have the job.'), style: context.text.bodySmall)],
          ]),
        ),
      ]),
    );
  }
}

/// What the pages above show and offer for one request.
class _Request {
  const _Request(this.r);
  final Json r;

  bool get _open => r.str('status') == 'open' && r.maybe('blockedReason') == null;

  /// The one thing to do about it.
  Widget? answer(BuildContext context) {
    final t = context.app.t;
    if (r.maybe('bookingId') != null) return BottomBar(child: HandyButton(t('Open the job'), trailing: LucideIcons.arrowRight, onPressed: () => open(context, JobScreen(id: r.str('bookingId')))));
    if (!_open) return null;
    final offer = r.child('myOffer'), quotations = r.list('myQuotations');
    if (r.str('mode') == 'urgent') {
      return BottomBar(
        child: Row(children: [
          SquareButton(LucideIcons.x, label: t('Not for me'), onPressed: () => _decline(context)),
          const SizedBox(width: 10),
          Expanded(child: HandyButton(t('Accept job'), look: Look.urgent, icon: LucideIcons.zap, onPressed: () => _accept(context))),
        ]),
      );
    }
    if (r.str('mode') == 'quote_visit') {
      if (offer?.str('status') == 'pending') return null;
      return BottomBar(child: HandyButton(t('Offer a visit'), icon: LucideIcons.calendarPlus, onPressed: () => open(context, VisitOfferForm(request: r), modal: true)));
    }
    if (quotations.any((q) => q.str('status') == 'submitted') || !r.flag('canQuoteAgain')) return null;
    return BottomBar(child: HandyButton(t('Write a quotation'), icon: LucideIcons.filePen, onPressed: () => open(context, RemoteQuotationForm(request: r), modal: true)));
  }

  Future<void> _accept(BuildContext context) async {
    final t = context.appNow.t, page = Navigator.of(context);
    final answer = await ask(
      context,
      title: t('Accept: {title}', {'title': r.str('title')}),
      intro: t("The customer sees your fee and arrival time before confirming the visit. Quote the repair only after inspecting, and don't start work until they approve it."),
      asks: [
        Ask('inspectionFeeLkr', t('Inspection fee (LKR)'), kind: AskKind.whole, initial: r.whole('suggestedVisitFeeLkr'), hint: t('0 = free. Max {MAX_INSPECTION_FEE_LKR}.', {'MAX_INSPECTION_FEE_LKR': formatLkr(maxFeeLkr).substring(4)})),
        Ask('etaMinutes', t('Can arrive in'), kind: AskKind.chips, initial: '60', choices: [for (final m in const [15, 30, 45, 60, 90, 120, 180, 240]) (value: '$m', label: m < 60 || m % 60 != 0 ? t('{m} minutes', {'m': m}) : t.n(m ~/ 60, '{n} hour', '{n} hours'))]),
        Ask('message', '${t('Message')} ${t('(optional)')}', kind: AskKind.area, max: 300, example: t("e.g. I'll bring a replacement trap")),
      ],
      action: 'acceptUrgentRequest',
      values: {'requestId': r.str('id')},
      submit: t('Accept job'),
    );
    final job = answer?.json.maybe('bookingId');
    if (job != null) unawaited(page.pushReplacement(MaterialPageRoute<void>(builder: (_) => JobScreen(id: job))));
  }

  Future<void> _decline(BuildContext context) async {
    final t = context.appNow.t, page = Navigator.of(context);
    final sure = await sureAbout(context, title: t('Hide this request?'), body: t("You won't see it again. Other technicians still can."), yes: t('Not for me'));
    if (!sure || !context.mounted) return;
    final answer = await perform(context, 'declineRequest', {'requestId': r.str('id')});
    if (answer.ok) page.pop();
  }

  List<Widget> page(BuildContext context) {
    final t = context.app.t, c = context.c, mode = r.str('mode'), urgent = mode == 'urgent', offer = r.child('myOffer'), quotations = r.list('myQuotations'), blocked = r.maybe('blockedReason');
    const white = Colors.white;
    final answered = offer != null || quotations.isNotEmpty;
    return [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: c.brand, borderRadius: BorderRadius.circular(Corners.large)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 6, children: [
            Tag(t(modeLabels[mode] ?? ''), tone: urgent ? Tone.urgent : Tone.brand, icon: modeIcons[mode]),
            if (r.str('status') != 'open') Tag(t(requestStatusLabels[r.str('status')] ?? '')),
          ]),
          const SizedBox(height: 12),
          Text(r.str('title'), style: context.text.headlineSmall!.copyWith(color: white)),
          Text(t(r.str('serviceName')), style: context.text.bodyMedium!.copyWith(color: white.withValues(alpha: 0.85))),
          const SizedBox(height: 12),
          for (final (icon, text) in [
            (LucideIcons.mapPin, placeText(context, r)),
            (LucideIcons.calendarClock, scheduleText(context, r.child('preferredSchedule'))),
            (LucideIcons.gauge, '${t(urgencyLabels[r.str('urgency')] ?? '')} — ${t(urgencyDescriptions[r.str('urgency')] ?? '')}'),
          ])
            IconLine(icon, text, color: white),
        ]),
      ),
      if (r.maybe('bookingId') != null) ...[gap16, Note(t('Open the job to see the address and what to do next.'), title: t('The customer chose you'), tone: Tone.success)],
      if (r.maybe('bookingId') == null && blocked != null) ...[gap16, Note(blocked, tone: Tone.warning)],
      if (offer != null) ...[gap16, _offer(context, offer)],
      if (quotations.isNotEmpty) ...[gap16, ..._quotations(context, quotations)],
      SectionTitle(t('The job')),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Detail(t('Description'), r.str('description')),
          Detail(t('Measurements'), r.maybe('measurements')),
          Detail(t('Site details'), r.maybe('siteConditions')),
          if (r.list('attachments').isNotEmpty) ...[Text(t('Photos & videos'), style: context.text.bodySmall), gap8, RequestMedia(files: r.list('attachments')), gap12],
          Row2(t('Requested'), formatAgo(r.time('createdAt')!, t)),
          if (r.str('status') == 'open') Row2(t('Open until'), formatDateTime(r.time('expiresAt')!, t.lang)),
        ]),
      ),
      gap16,
      if (r.maybe('conversationId') != null)
        ChatLine(conversationId: r.maybe('conversationId'), label: t('Message the customer'))
      else if (!urgent && !answered && r.str('status') == 'open')
        Text(t(mode == 'quote_visit' ? 'Messaging opens once you send an offer.' : 'Messaging opens once you send a quotation.'), textAlign: TextAlign.center, style: context.text.bodySmall),
      gap12,
      Note(t("The customer's exact address, contact number and access instructions are shared only if you're chosen."), icon: LucideIcons.lock),
    ];
  }

  Widget _offer(BuildContext context, Json o) {
    final t = context.app.t, status = o.str('status'), pending = status == 'pending' && r.str('status') == 'open', chosen = o.child('chosenVisit');
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('Your offer'), style: context.text.titleLarge)),
          Tag(
            t(switch (status) { 'pending' => 'Awaiting decision', 'selected' => 'Accepted', 'withdrawn' => 'Withdrawn', _ => 'Not selected' }),
            tone: switch (status) { 'pending' => Tone.warning, 'selected' => Tone.success, _ => Tone.neutral },
          ),
        ]),
        gap8,
        if (status == 'withdrawn') Text(t('You withdrew this offer.'), style: context.text.bodyMedium),
        if (status == 'not_selected') Text(t('The customer chose another technician.'), style: context.text.bodyMedium),
        Row2(t('Visit fee'), feeText(context, o.whole('inspectionFeeLkr')), strong: true),
        if (chosen != null)
          Row2(t('Agreed visit'), slotText(context, chosen))
        else ...[
          gap8,
          Text(t('Times offered'), style: context.text.bodySmall),
          for (final v in o.list('proposedVisits')) IconLine(LucideIcons.clock, slotText(context, v), color: context.c.foreground),
        ],
        if (o.maybe('message') != null) ...[gap8, Text('“${o.str('message')}”', style: context.text.bodyMedium)],
        if (pending) ...[
          gap16,
          Row(children: [
            Expanded(child: HandyButton(t('Change offer'), look: Look.soft, onPressed: () => open(context, VisitOfferForm(request: r), modal: true))),
            const SizedBox(width: 10),
            Expanded(child: _Withdraw(label: t('Withdraw offer'), action: 'withdrawVisitOffer', values: {'requestId': r.str('id')})),
          ]),
        ],
      ]),
    );
  }

  List<Widget> _quotations(BuildContext context, List<Json> quotations) {
    final t = context.app.t, current = quotations.first, waiting = current.str('status') == 'submitted' && r.str('status') == 'open';
    return [
      QuotationCard(
        quotation: current,
        actions: !waiting
            ? null
            : Row(children: [
                if (r.flag('canQuoteAgain')) ...[
                  Expanded(child: HandyButton(t('Write a new version'), look: Look.soft, onPressed: () => open(context, RemoteQuotationForm(request: r, before: current), modal: true))),
                  const SizedBox(width: 10),
                ],
                Expanded(child: _Withdraw(label: t('Withdraw quotation'), action: 'withdrawRemoteQuotation', values: {'quotationId': current.str('id')})),
              ]),
      ),
      for (final q in quotations.skip(1)) ...[gap12, QuotationCard(quotation: q, open: false)],
    ];
  }
}

class _Withdraw extends StatelessWidget {
  const _Withdraw({required this.label, required this.action, required this.values});
  final String label, action;
  final Map<String, Object?> values;

  @override
  Widget build(BuildContext context) => ActButton(label, look: Look.danger, act: () async {
        final t = context.appNow.t;
        final sure = await sureAbout(context, title: '$label?', body: t('The customer can no longer choose it.'), yes: t('Withdraw'));
        if (sure && context.mounted) await perform(context, action, values);
      });
}

/// A visit fee and up to three times to come.
class VisitOfferForm extends StatefulWidget {
  const VisitOfferForm({super.key, required this.request});
  final Json request;
  @override
  State<VisitOfferForm> createState() => _VisitOfferFormState();
}

class _VisitOfferFormState extends State<VisitOfferForm> {
  static const _most = 3;
  late final Json? _before = widget.request.child('myOffer')?.str('status') == 'pending' ? widget.request.child('myOffer') : null;
  late final _fee = TextEditingController(text: '${_before?.whole('inspectionFeeLkr') ?? widget.request.whole('suggestedVisitFeeLkr')}');
  late final _message = TextEditingController(text: _before?.maybe('message'));
  late final List<({String date, String slot})> _visits = [for (final v in _before?.list('proposedVisits') ?? const <Json>[]) (date: v.str('date'), slot: v.str('timeSlot'))];
  late String _day = _visits.firstOrNull?.date ?? _wished ?? addDays(colomboToday(), 1);

  String? get _wished {
    final day = widget.request.child('preferredSchedule')?.maybe('date');
    return day == null || day.compareTo(colomboToday()) < 0 ? null : day;
  }

  @override
  void dispose() {
    _fee.dispose();
    _message.dispose();
    super.dispose();
  }

  void _tap(String slot) {
    final visit = (date: _day, slot: slot);
    if (!_visits.contains(visit) && _visits.length >= _most) return say(context, context.appNow.t('Offer up to {1} visit times', {'1': _most}));
    setState(() => _visits.contains(visit) ? _visits.remove(visit) : _visits.add(visit));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, today = colomboToday();
    return FormScreen(
      title: t(_before == null ? 'Offer a visit' : 'Change your offer'),
      intro: t('The customer compares visit fees, times and profiles, then chooses one technician.'),
      action: 'submitVisitOffer',
      values: () => {
        'requestId': widget.request.str('id'),
        'inspectionFeeLkr': _fee.text,
        'proposedVisits': [for (final v in _visits) {'date': v.date, 'timeSlot': v.slot}],
        'message': _message.text,
      },
      submit: t(_before == null ? 'Send offer' : 'Update offer'),
      fields: (context, error) => [
        Note(scheduleText(context, widget.request.child('preferredSchedule')), title: t("Customer's timing"), icon: LucideIcons.calendarClock),
        const SizedBox(height: 18),
        HandyField(
          label: t('Visit fee (LKR)'),
          controller: _fee,
          digits: true,
          error: error('inspectionFeeLkr'),
          hint: t('Covers the visit and inspection only — quote repairs separately after inspecting. 0 = free, max {MAX_INSPECTION_FEE_LKR}.', {'MAX_INSPECTION_FEE_LKR': formatLkr(maxFeeLkr).substring(4)}),
        ),
        Labelled(
          label: t('When can you visit?'),
          hint: t('Pick a day, then the times that suit you. Up to {count}.', {'count': _most}),
          error: error('proposedVisits'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DayStrip(value: _day, first: today, last: addDays(today, 30), onChanged: (d) => setState(() => _day = d)),
            gap12,
            Chips<String>(choices: [for (final e in timeSlotLabels.entries) (value: e.key, label: t(e.value))], chosen: {for (final v in _visits) if (v.date == _day) v.slot}, onTap: _tap),
          ]),
        ),
        if (_visits.isNotEmpty)
          Labelled(
            label: t('Times offered'),
            child: Column(children: [
              for (final v in [..._visits]..sort((a, b) => a.date.compareTo(b.date)))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                    radius: Corners.medium,
                    child: Row(children: [
                      Expanded(child: Text('${formatShortDay(v.date, t.lang)} · ${t(timeSlotLabels[v.slot]!)}', style: context.text.titleSmall)),
                      RoundButton(LucideIcons.x, label: t('Remove'), onPressed: () => setState(() => _visits.remove(v))),
                    ]),
                  ),
                ),
            ]),
          ),
        HandyField(label: '${t('Message')} ${t('(optional)')}', controller: _message, error: error('message'), lines: 2, max: 300, example: t("e.g. I'll bring a moisture meter to check the wall")),
      ],
    );
  }
}
