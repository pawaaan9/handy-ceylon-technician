import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'online.dart';
import 'request.dart';

const _timings = {'asap': 'As soon as possible', 'scheduled': 'On a set date', 'flexible': 'Flexible'};

/// The second tab: open requests this technician covers, newest first.
class RequestsPage extends StatefulWidget {
  const RequestsPage({super.key, this.alone = false});

  /// Opened on its own, from a notification.
  final bool alone;
  @override
  State<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends State<RequestsPage> {
  String _type = '';
  Map<String, String> _filters = const {};

  /// The categories, services and districts there can be requests in; from the last answer.
  Json _covered = const {};
  Json? _ready;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t;
    return SheetPage(
      backdrop: const Streets(),
      top: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (widget.alone) Padding(padding: const EdgeInsets.only(right: 6), child: RoundButton(LucideIcons.chevronLeft, label: t('Back'), front: Colors.white, onPressed: () => Navigator.of(context).maybePop())),
          Expanded(child: Text(t('Job requests'), style: context.text.headlineMedium!.copyWith(color: Colors.white))),
          RoundButton(LucideIcons.slidersHorizontal, label: t('Filter'), back: Colors.white, front: HandyColors.light.brand, dot: _filters.isNotEmpty, onPressed: _filter),
        ]),
        gap12,
        Loaded(
          screen: 'technician/calendar',
          waiting: const SizedBox(height: 58),
          frame: (_, _) => const SizedBox(height: 58),
          builder: (context, data, _) {
            final profile = (data as Map).cast<String, dynamic>();
            return OnlineSwitch(short: true, online: profile.str('availability') == 'online', suspended: profile.str('verificationStatus') == 'suspended');
          },
        ),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 0, 2),
          child: Centered(
            child: SizedBox(
              width: double.infinity,
              child: Chips<String>(scroll: true, choices: [(value: '', label: t('All')), for (final e in modeLabels.entries) (value: e.key, label: t(e.value))], chosen: {_type}, onTap: (v) => setState(() => _type = v)),
            ),
          ),
        ),
        Expanded(
          child: PagedList(
            screen: 'technician/requests',
            pageIn: 'page',
            params: {'type': _type, ..._filters},
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            header: _header,
            // While suspended, the note above already says why there is nothing.
            empty: Builder(
              builder: (_) => _ready?.flag('canQuote') == false
                  ? const SizedBox.shrink()
                  : EmptyState(
                      icon: LucideIcons.inbox,
                      title: t(_type.isEmpty && _filters.isEmpty ? 'No requests right now' : 'No requests match these filters'),
                      body: t(_type.isEmpty && _filters.isEmpty ? 'New requests in your categories and districts appear here.' : 'Try fewer filters, or clear them to see everything you cover.'),
                      action: _type.isEmpty && _filters.isEmpty ? null : t('Clear filters'),
                      onAction: () => setState(() {
                        _type = '';
                        _filters = const {};
                      }),
                    ),
            ),
            item: (context, r) => QueueCard(request: r, technician: () => _ready),
          ),
        ),
      ]),
    );
  }

  Widget _header(BuildContext context, Json answer) {
    _covered = answer.child('covered') ?? _covered;
    _ready = answer.child('technician');
    final t = context.app.t, ready = _ready, blocked = ready?.maybe('blockedReason');
    if (blocked == null) return const SizedBox.shrink();
    // Being offline only stops urgent jobs; without quoting either, there is nothing to answer.
    final quoting = ready!.flag('canQuote');
    if (quoting && ready.str('availability') == 'offline') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Note(quoting ? t('{blockedReason} You can still send visit offers and quotations.', {'blockedReason': blocked}) : blocked, title: quoting ? null : t('Requests are unavailable'), tone: Tone.warning),
    );
  }

  Future<void> _filter() async {
    final picked = await showModalBottomSheet<Map<String, String>>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => _Filters(covered: _covered, now: _filters));
    if (picked != null && mounted) setState(() => _filters = picked);
  }
}

class _Filters extends StatefulWidget {
  const _Filters({required this.covered, required this.now});
  final Json covered;
  final Map<String, String> now;
  @override
  State<_Filters> createState() => _FiltersState();
}

class _FiltersState extends State<_Filters> {
  late final Map<String, String> _v = {...widget.now};

  void _set(String field, String value) => setState(() {
        value.isEmpty ? _v.remove(field) : _v[field] = value;
        if (field == 'category') _v.remove('service');
      });

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, covered = widget.covered;
    List<Choice<String>> withAny(String any, Iterable<Choice<String>> rest) => [(value: '', label: t(any)), ...rest];
    return WithCatalogue(
      waiting: const SizedBox(height: 300),
      builder: (context, catalogue) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t('Filter'), style: context.text.headlineSmall),
          const SizedBox(height: 18),
          PickField<String>(
            label: t('Category'),
            choices: withAny('All my categories', [for (final id in covered.strings('categoryIds')) (value: id, label: t(catalogue.category(id)?.str('name') ?? id))]),
            value: _v['category'] ?? '',
            onChanged: (v) => _set('category', v),
          ),
          if (_v['category'] != null)
            PickField<String>(
              label: t('Service'),
              choices: withAny('All services', [for (final s in catalogue.servicesOf(_v['category'])) if (covered.strings('serviceIds').contains(s.str('id'))) (value: s.str('id'), label: t(s.str('name')))]),
              value: _v['service'] ?? '',
              onChanged: (v) => _set('service', v),
            ),
          PickField<String>(label: t('District'), choices: withAny('All my districts', [for (final d in covered.strings('districts')) (value: d, label: t(d))]), value: _v['district'] ?? '', onChanged: (v) => _set('district', v)),
          Labelled(label: t('Urgency'), child: Chips<String>(choices: withAny('Any urgency', [for (final e in urgencyLabels.entries) (value: e.key, label: t(e.value))]), chosen: {_v['urgency'] ?? ''}, onTap: (v) => _set('urgency', v))),
          Labelled(label: t('Timing'), child: Chips<String>(choices: withAny('Any timing', [for (final e in _timings.entries) (value: e.key, label: t(e.value))]), chosen: {_v['timing'] ?? ''}, onTap: (v) => _set('timing', v))),
          HandyButton(t('Apply filters'), onPressed: () => Navigator.pop(context, _v)),
          gap8,
          HandyButton(t('Clear filters'), look: Look.plain, onPressed: () => Navigator.pop(context, <String, String>{})),
        ]),
      ),
    );
  }
}

/// One open request.
class QueueCard extends StatelessWidget {
  const QueueCard({super.key, required this.request, required this.technician});
  final Json request;

  /// As the website last said: whether they can take urgent jobs.
  final Json? Function() technician;

  @override
  Widget build(BuildContext context) {
    final r = request, t = context.app.t, mode = r.str('mode'), urgent = mode == 'urgent', files = r.whole('attachmentCount'), mine = r.maybe('myResponse'), urgency = r.str('urgency');
    return Panel(
      onTap: () => open(context, urgent ? UrgentScreen(request: r, technician: technician()) : RequestScreen(id: r.str('id'))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: urgent ? context.c.urgentSoft : context.c.accent, borderRadius: BorderRadius.circular(14)), child: Icon(modeIcons[mode], size: 21, color: urgent ? context.c.urgent : toneOf(context, Tone.brand).text)),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.str('title'), style: context.text.titleMedium),
              Text('${t(r.str('serviceName'))} · ${placeText(context, r)}', style: context.text.bodySmall),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Text(r.str('description'), maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium!.copyWith(color: context.c.mutedForeground)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (mine != null) Tag(t(mine == 'offer_pending' ? 'Offer sent' : 'Quotation sent'), tone: Tone.success, icon: LucideIcons.check),
          Tag(t(modeLabels[mode] ?? ''), tone: urgent ? Tone.urgent : Tone.brand),
          if (urgency != 'normal') Tag(t(urgencyLabels[urgency] ?? ''), tone: urgencyTones[urgency] ?? Tone.neutral),
          Text(
            [formatAgo(r.time('createdAt')!, t), if (files > 0) t.n(files, '{n} file', '{n} files')].join(' · '),
            style: context.text.bodySmall,
          ),
        ]),
      ]),
    );
  }
}
