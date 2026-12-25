import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'form.dart';

/// One line of a price while it's being written.
class _Line {
  _Line([Json? from])
      : kind = from?.str('kind') ?? 'labour',
        what = TextEditingController(text: from?.maybe('description')),
        quantity = TextEditingController(text: '${from?.whole('quantity', 1) ?? 1}'),
        price = TextEditingController(text: from == null ? '' : '${from.whole('unitPriceLkr')}');

  String kind;
  final TextEditingController what, quantity, price;

  int get amount => (int.tryParse(quantity.text) ?? 0) * (int.tryParse(price.text) ?? 0);
  Json get value => {'kind': kind, 'description': what.text, 'quantity': quantity.text, 'unitPriceLkr': price.text};
  void dispose() {
    what.dispose();
    quantity.dispose();
    price.dispose();
  }
}

/// The items of a price, shared by both kinds of quotation.
mixin _Pricing<T extends StatefulWidget> on State<T> {
  final String submissionKey = newKey();
  final List<_Line> lines = [];

  void startWith(List<Json> items) => lines.addAll(items.isEmpty ? [_Line()] : [for (final i in items) _Line(i)]);
  int get total => lines.fold(0, (sum, l) => sum + l.amount);
  List<Json> get lineValues => [for (final l in lines) l.value];

  void disposeLines() {
    for (final l in lines) {
      l.dispose();
    }
  }

  List<Widget> items(BuildContext context, ErrorOf error) {
    final t = context.app.t;
    return [
      Text(t('Items'), style: context.text.titleLarge),
      gap8,
      for (final (i, line) in lines.indexed)
        Padding(
          key: ObjectKey(line),
          padding: const EdgeInsets.only(bottom: 12),
          child: Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Chips<String>(choices: [for (final e in const {'labour': 'Labour', 'materials': 'Materials', 'additional': 'Additional'}.entries) (value: e.key, label: t(e.value))], chosen: {line.kind}, onTap: (v) => setState(() => line.kind = v))),
                if (lines.length > 1)
                  RoundButton(LucideIcons.trash2, label: t('Remove item {index}', {'index': i + 1}), front: context.c.destructive, onPressed: () {
                    setState(() => lines.remove(line));
                    WidgetsBinding.instance.addPostFrameCallback((_) => line.dispose());
                  }),
              ]),
              const SizedBox(height: 14),
              HandyField(label: t('Description'), controller: line.what, error: error('lineItems.$i.description'), example: t('e.g. Replace P-trap'), max: 200, capital: TextCapitalization.sentences, bottom: 14),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 2, child: HandyField(label: t('Quantity'), controller: line.quantity, digits: true, error: error('lineItems.$i.quantity'), onChanged: (_) => setState(() {}), bottom: 0)),
                const SizedBox(width: 12),
                Expanded(flex: 3, child: HandyField(label: t('Unit price (LKR)'), controller: line.price, digits: true, error: error('lineItems.$i.unitPriceLkr'), onChanged: (_) => setState(() {}), bottom: 0)),
              ]),
              if (line.amount > 0) Padding(padding: const EdgeInsets.only(top: 12), child: Text(formatLkr(line.amount), textAlign: TextAlign.end, style: context.text.titleMedium)),
            ]),
          ),
        ),
      if (error('lineItems') != null && !lines.indexed.any((l) => error('lineItems.${l.$1}') != null)) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(error('lineItems')!, style: context.text.bodySmall!.copyWith(color: context.c.destructive))),
      if (lines.length < 30) HandyButton(t('Add item'), look: Look.soft, icon: LucideIcons.plus, onPressed: () => setState(() => lines.add(_Line()))),
      gap24,
    ];
  }
}

/// The price after inspecting, or a new one when the job turned out different.
class SiteQuotationForm extends StatefulWidget {
  const SiteQuotationForm({super.key, required this.booking});
  final Json booking;
  @override
  State<SiteQuotationForm> createState() => _SiteQuotationFormState();
}

class _SiteQuotationFormState extends State<SiteQuotationForm> with _Pricing {
  late final bool _change = (widget.booking.child('allowed') ?? const {}).flag('quotationIsPriceChange');

  /// The last price: a revision usually changes a line or two of it.
  late final Json? _last = widget.booking.list('quotations').firstOrNull;
  late final _why = TextEditingController(), _found = TextEditingController(text: _last?.maybe('inspectionFindings'));
  late final _hours = TextEditingController(text: _last?.maybeWhole('estimatedDurationHours')?.toString()), _notes = TextEditingController(text: _last?.maybe('notes'));

  @override
  void initState() {
    super.initState();
    startWith(_last?.list('lineItems') ?? const []);
  }

  @override
  void dispose() {
    disposeLines();
    for (final c in [_why, _found, _hours, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, fee = widget.booking.whole('inspectionFeeLkr'), online = widget.booking.str('mode') == 'quote_online';
    return FormScreen(
      title: t(_change ? 'Revised quotation' : 'Quotation'),
      intro: [
        t(_change
            ? "The accepted quotation stays on record. Explain what's different on site and itemize the full revised price; the customer must approve it before you do any extra paid work."
            : "Itemize labour, materials and any additional charges. Don't start repairs until the customer approves."),
        if (fee > 0) t(' The agreed visit fee ({inspectionFee}) is added automatically.', {'inspectionFee': formatLkr(fee)}).trim(),
      ].join(' '),
      action: 'submitQuotation',
      values: () => {
        'bookingId': widget.booking.str('id'),
        'submissionKey': submissionKey,
        'inspectionFindings': _found.text,
        'lineItems': lineValues,
        'estimatedDurationHours': _hours.text,
        'notes': _notes.text,
        'revisionReason': _why.text,
      },
      label: t('Total'),
      value: formatLkr(total + fee),
      submit: t(_change ? 'Send revised quotation' : 'Send quotation'),
      fields: (context, error) => [
        if (_change) HandyField(label: t('Why is the price or scope changing?'), controller: _why, error: error('revisionReason'), lines: 2, max: 500, example: t('e.g. The wall behind the tiles is damp and needs treating before re-tiling.')),
        HandyField(label: t(online ? 'What did you find on site?' : 'What did you find?'), controller: _found, error: error('inspectionFindings'), lines: 3, max: 2000, example: t('The cause of the problem and what needs to be done.')),
        ...items(context, error),
        HandyField(label: '${t('Estimated hours of work')} ${t('(optional)')}', controller: _hours, digits: true, error: error('estimatedDurationHours')),
        HandyField(label: '${t('Notes')} ${t('(optional)')}', controller: _notes, error: error('notes'), lines: 2, max: 1000, example: t("Warranty, brands, what's excluded")),
      ],
    );
  }
}

/// A price from the description and photos alone.
class RemoteQuotationForm extends StatefulWidget {
  const RemoteQuotationForm({super.key, required this.request, this.before});
  final Json request;

  /// The quotation this one replaces.
  final Json? before;
  @override
  State<RemoteQuotationForm> createState() => _RemoteQuotationFormState();
}

class _RemoteQuotationFormState extends State<RemoteQuotationForm> with _Pricing {
  late final Json? _b = widget.before;
  late final _hours = TextEditingController(text: _b?.maybeWhole('estimatedDurationHours')?.toString()), _days = TextEditingController(text: '7');
  late final _assumed = TextEditingController(text: _b?.maybe('assumptions')), _excluded = TextEditingController(text: _b?.maybe('exclusions')), _notes = TextEditingController(text: _b?.maybe('notes'));

  @override
  void initState() {
    super.initState();
    startWith(_b?.list('lineItems') ?? const []);
  }

  @override
  void dispose() {
    disposeLines();
    for (final c in [_hours, _days, _assumed, _excluded, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t;
    return FormScreen(
      title: t(_b == null ? 'Send a quotation' : 'Replace your quotation'),
      intro: t(_b == null ? 'Only the customer sees your price, never other technicians.' : 'This replaces the quotation you sent.'),
      action: 'submitRemoteQuotation',
      values: () => {
        'requestId': widget.request.str('id'),
        'submissionKey': submissionKey,
        'lineItems': lineValues,
        'estimatedDurationHours': _hours.text,
        'validForDays': _days.text,
        'assumptions': _assumed.text,
        'exclusions': _excluded.text,
        'notes': _notes.text,
      },
      label: t('Total'),
      value: formatLkr(total),
      submit: t(_b == null ? 'Send quotation' : 'Replace my quotation'),
      fields: (context, error) => [
        ...items(context, error),
        HandyField(label: t('Estimated hours of work'), controller: _hours, digits: true, error: error('estimatedDurationHours')),
        HandyField(label: t('Price valid for (days)'), controller: _days, digits: true, error: error('validForDays'), hint: t("Up to {MAX_QUOTE_VALID_DAYS} days. The customer can't select it after that.", {'MAX_QUOTE_VALID_DAYS': 30})),
        HandyField(label: '${t('Assumptions')} ${t('(optional)')}', controller: _assumed, error: error('assumptions'), lines: 2, max: 1000, example: t('e.g. Walls are sound plaster; furniture moved before we start'), hint: t("What your price relies on. If the site differs, you'll need the customer's approval for a revised price.")),
        HandyField(label: '${t('Exclusions')} ${t('(optional)')}', controller: _excluded, error: error('exclusions'), lines: 2, max: 1000, example: t('e.g. Ceiling, wall repairs, disposal of old tiles'), hint: t("What the price doesn't cover.")),
        HandyField(label: '${t('Notes')} ${t('(optional)')}', controller: _notes, error: error('notes'), lines: 2, max: 1000, example: t('Warranty, brands, earliest start')),
      ],
    );
  }
}
