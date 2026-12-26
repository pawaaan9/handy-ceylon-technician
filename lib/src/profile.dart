import 'dart:async';

import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';
import 'package:url_launcher/url_launcher.dart';

import 'calendar.dart';
import 'form.dart';

/// What customers see when they compare technicians, and what decides which requests arrive.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => ReadPage(title: context.t('Profile and services'), screen: 'technician/profile', builder: _page);

  List<Widget> _page(BuildContext context, Json p) {
    final t = context.app.t, radius = p.maybeWhole('travelRadiusKm'), fee = p.maybeWhole('baseVisitFeeLkr');
    return [
      if (p.child('completion')!.whole('percent') < 100) ...[CompletionPanel(profile: p), gap16],
      _part(context, t('Personal and contact details'), ContactForm(profile: p), [
        Row(children: [
          const PhotoEditor(size: 76),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              VerifiedName(p.str('displayName'), verified: p.str('verificationStatus') == 'approved'),
              RatingLine(average: p.number('ratingAverage'), count: p.whole('ratingCount'), jobs: p.whole('completedJobs')),
            ]),
          ),
        ]),
        gap12,
        Row2(t('Mobile number'), p.maybe('phoneNumber') == null ? t('Not added') : formatMobile(p.maybe('phoneNumber'))),
        Row2(t('Email address'), p.maybe('email') ?? t('No email')),
        Text(t("Your number is shared with a customer only while you're assigned to their job."), style: context.text.bodySmall),
      ]),
      _part(context, t('About you'), AboutForm(profile: p), [
        Text(p.maybe('bio') ?? t('No biography yet.'), style: context.text.bodyLarge),
        gap8,
        Row2(t('Experience'), t.n(p.whole('yearsOfExperience'), '{n} year', '{n} years')),
        Row2(t('Home base'), placeText(context, p)),
        Row2(t('Languages'), p.strings('languages').isEmpty ? t('Not set') : [for (final l in p.strings('languages')) t(languageLabels[l] ?? l)].join(', ')),
        if (p.strings('skills').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 6, runSpacing: 6, children: [for (final s in p.strings('skills')) Tag(s)])),
      ]),
      _part(context, t('Services and service area'), ServicesForm(profile: p), [
        WithCatalogue(
          waiting: const SizedBox(height: 60),
          builder: (context, catalogue) {
            final chosen = p.child('servicesByCategory') ?? const {};
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final id in p.strings('categoryIds'))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(categoryIcon(catalogue.category(id)?.maybe('icon')), size: 19, color: context.c.primary),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t(catalogue.category(id)?.str('name') ?? id), style: context.text.titleSmall),
                        Text(chosen.containsKey(id) && chosen.strings(id).isNotEmpty ? [for (final s in chosen.strings(id)) t(catalogue.service(s)?.str('name') ?? s)].join(', ') : t('All services'), style: context.text.bodySmall),
                      ]),
                    ),
                  ]),
                ),
            ]);
          },
        ),
        gap8,
        Row2(t('Districts'), [for (final d in p.strings('serviceDistricts')) t(d)].join(', ')),
        Row2(t('Travel radius'), radius == null ? t('Not set') : t('{travelRadiusKm} km', {'travelRadiusKm': radius})),
        Row2(t('Usual visit fee'), fee == null ? t('Not set') : feeText(context, fee)),
      ]),
      _part(context, t('Qualifications and certifications'), CredentialsForm(profile: p), [
        Text(p.maybe('qualifications') ?? t('No qualifications added.'), style: context.text.bodyLarge),
        for (final c in p.list('certifications')) IconLine(LucideIcons.award, [c.str('name'), if (c.maybe('issuer') != null) c.str('issuer'), if (c.maybeWhole('year') != null) '${c.whole('year')}'].join(' · '), color: context.c.foreground),
      ]),
      _Documents(profile: p),
    ];
  }

  Widget _part(BuildContext context, String title, Widget form, List<Widget> lines) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(title, style: context.text.titleMedium)),
              TextLink(context.t('Edit'), icon: LucideIcons.pencil, onTap: () => open(context, form, modal: true)),
            ]),
            gap8,
            ...lines,
          ]),
        ),
      );
}

/// How complete the profile is, with each missing part one tap away.
class CompletionPanel extends StatelessWidget {
  const CompletionPanel({super.key, required this.profile});
  final Json profile;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, all = profile.child('completion')!, items = all.list('items'), missing = [for (final i in items) if (!i.flag('done')) i];
    Widget form(String key) => switch (key) {
          'contact' || 'photo' => const ProfileScreen(),
          'services' => ServicesForm(profile: profile),
          'hours' => ScheduleForm(now: profile),
          'credentials' => CredentialsForm(profile: profile),
          _ => AboutForm(profile: profile),
        };
    return Panel(
      color: context.c.sand,
      outlined: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t('Profile completion'), style: context.text.titleMedium)),
          Text('${all.whole('percent')}%', style: context.text.titleLarge),
        ]),
        gap8,
        ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: all.whole('percent') / 100, minHeight: 7, color: context.c.primary, backgroundColor: context.c.card)),
        gap8,
        Text(t('{count} of {count2} done. Full profiles are easier to choose.', {'count': items.length - missing.length, 'count2': items.length}), style: context.text.bodySmall!.copyWith(color: context.c.foreground)),
        for (final i in missing)
          TextLink(t(i.str('label')), icon: LucideIcons.circlePlus, onTap: () => open(context, form(i.str('key')), modal: i.str('key') != 'contact' && i.str('key') != 'photo')),
      ]),
    );
  }
}

class ContactForm extends StatefulWidget {
  const ContactForm({super.key, required this.profile});
  final Json profile;
  @override
  State<ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<ContactForm> {
  late final _name = TextEditingController(text: widget.profile.str('displayName')), _phone = TextEditingController(text: formatMobile(widget.profile.maybe('phoneNumber')));

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t;
    return FormScreen(
      title: t('Edit contact details'),
      action: 'updateTechnicianContact',
      values: () => {'fullName': _name.text, 'phoneNumber': _phone.text},
      submit: t('Save changes'),
      done: t('Your profile has been saved.'),
      onSent: (context, _) {
        unawaited(context.appNow.refreshUser());
        Navigator.pop(context);
      },
      fields: (context, error) => [
        HandyField(label: t('Full name'), controller: _name, error: error('fullName'), capital: TextCapitalization.words, autofill: const [AutofillHints.name]),
        HandyField(label: t('Mobile number'), controller: _phone, error: error('phoneNumber'), keyboard: TextInputType.phone, example: '077 123 4567', hint: t("Shared with a customer only while you're assigned to their job."), autofill: const [AutofillHints.telephoneNumber]),
      ],
    );
  }
}

class AboutForm extends StatefulWidget {
  const AboutForm({super.key, required this.profile});
  final Json profile;
  @override
  State<AboutForm> createState() => _AboutFormState();
}

class _AboutFormState extends State<AboutForm> {
  late final Json _p = widget.profile;
  late final _bio = TextEditingController(text: _p.maybe('bio')), _years = TextEditingController(text: '${_p.whole('yearsOfExperience')}');
  late final _city = TextEditingController(text: _p.maybe('city')), _skills = TextEditingController(text: _p.strings('skills').join(', '));
  late String? _district = _p.maybe('district');
  late Set<String> _languages = _p.strings('languages').toSet();

  @override
  void dispose() {
    for (final c in [_bio, _years, _city, _skills]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t;
    return FormScreen(
      title: t('Edit about you'),
      intro: t('Customers see this when they compare technicians.'),
      action: 'updateTechnicianAbout',
      values: () => {'bio': _bio.text, 'yearsOfExperience': _years.text, 'district': _district ?? '', 'city': _city.text, 'languages': [..._languages], 'skills': _skills.text},
      submit: t('Save changes'),
      done: t('Your profile has been saved.'),
      fields: (context, error) => [
        HandyField(label: t('Biography'), controller: _bio, error: error('bio'), lines: 5, max: 1000, hint: t("What you do and the jobs you're best at. Customers see this when comparing technicians (50–1000 characters).")),
        HandyField(label: t('Years of experience'), controller: _years, error: error('yearsOfExperience'), digits: true),
        PickField<String>(label: t('Home district'), placeholder: t('Select a district'), choices: districtChoices(context), value: _district, error: error('district'), onChanged: (v) => setState(() => _district = v)),
        HandyField(label: t('City or town'), controller: _city, error: error('city'), capital: TextCapitalization.words, max: 60),
        ManyChips(label: t('Languages you speak with customers'), choices: [for (final e in languageLabels.entries) (value: e.key, label: t(e.value))], chosen: _languages, error: error('languages'), onChanged: (v) => setState(() => _languages = v)),
        HandyField(label: t('Skills'), controller: _skills, error: error('skills'), lines: 2, example: t('e.g. PPR pipe fitting, inverter AC servicing'), hint: t('Separate skills with commas.')),
      ],
    );
  }
}

class ServicesForm extends StatefulWidget {
  const ServicesForm({super.key, required this.profile});
  final Json profile;
  @override
  State<ServicesForm> createState() => _ServicesFormState();
}

class _ServicesFormState extends State<ServicesForm> {
  late final Json _p = widget.profile;
  late final _radius = TextEditingController(text: _p.maybeWhole('travelRadiusKm')?.toString()), _fee = TextEditingController(text: _p.maybeWhole('baseVisitFeeLkr')?.toString());
  late Set<String> _categories = _p.strings('categoryIds').toSet(), _districts = _p.strings('serviceDistricts').toSet();
  late final Set<String> _services = {for (final list in (_p.child('servicesByCategory') ?? const {}).values) if (list is List) ...list.whereType<String>()};

  @override
  void dispose() {
    _radius.dispose();
    _fee.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t;
    return WithCatalogue(
      waiting: SubPage(title: t('Edit services and area'), close: true, body: const Waiting()),
      builder: (context, catalogue) => FormScreen(
        title: t('Edit services and area'),
        intro: t('Requests are matched on these categories, services and districts.'),
        action: 'updateTechnicianServices',
        values: () => {
          'categoryIds': [..._categories],
          'serviceIds': [for (final id in _services) if (_categories.contains(catalogue.service(id)?.str('categoryId'))) id],
          'serviceDistricts': [..._districts],
          'travelRadiusKm': _radius.text,
          'baseVisitFeeLkr': _fee.text,
        },
        submit: t('Save changes'),
        done: t('Your profile has been saved.'),
        fields: (context, error) => [
          ManyChips(
            label: t('Service categories'),
            hint: t('You receive requests in these categories only.'),
            choices: [for (final c in catalogue.categories) (value: c.str('id'), label: t(c.str('name')))],
            iconOf: (id) => categoryIcon(catalogue.category(id)?.maybe('icon')),
            chosen: _categories,
            error: error('categoryIds'),
            onChanged: (v) => setState(() => _categories = v),
          ),
          Labelled(
            label: t('Specific services (optional)'),
            hint: t('Leave a category with nothing ticked to receive all of its requests. Tick services to receive only those.'),
            error: error('serviceIds'),
            child: Panel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(children: [
                for (final c in catalogue.categories)
                  if (_categories.contains(c.str('id')) && catalogue.servicesOf(c.str('id')).isNotEmpty)
                    Builder(builder: (context) {
                      final own = catalogue.servicesOf(c.str('id')), chosen = {for (final s in own) if (_services.contains(s.str('id'))) s.str('id')};
                      return Fold(
                        key: ValueKey(c.str('id')),
                        title: '${t(c.str('name'))} — ${chosen.isEmpty ? t('all services') : t('{chosen} selected', {'chosen': chosen.length})}',
                        children: [
                          Chips<String>(choices: [for (final s in own) (value: s.str('id'), label: t(s.str('name')))], chosen: chosen, onTap: (id) => setState(() => _services.contains(id) ? _services.remove(id) : _services.add(id))),
                        ],
                      );
                    }),
              ]),
            ),
          ),
          ManyChips(label: t('Service area: districts you travel to'), choices: districtChoices(context), chosen: _districts, error: error('serviceDistricts'), onChanged: (v) => setState(() => _districts = v)),
          HandyField(label: '${t('Travel radius (km)')} ${t('(optional)')}', controller: _radius, digits: true, error: error('travelRadiusKm'), hint: t('How far from your home town you travel (1–{MAX_TRAVEL_RADIUS_KM} km).', {'MAX_TRAVEL_RADIUS_KM': 200})),
          HandyField(
            label: '${t('Usual visit fee (LKR)')} ${t('(optional)')}',
            controller: _fee,
            digits: true,
            error: error('baseVisitFeeLkr'),
            hint: t('Whole rupees, 0 for free visits, up to {MAX_INSPECTION_FEE_LKR}. Pre-fills your offers; you can change it per job. Repair charges are always quoted separately.', {'MAX_INSPECTION_FEE_LKR': '25,000'}),
          ),
        ],
      ),
    );
  }
}

typedef _Certificate = ({TextEditingController name, TextEditingController issuer, TextEditingController year});

class CredentialsForm extends StatefulWidget {
  const CredentialsForm({super.key, required this.profile});
  final Json profile;
  @override
  State<CredentialsForm> createState() => _CredentialsFormState();
}

class _CredentialsFormState extends State<CredentialsForm> {
  late final _qualifications = TextEditingController(text: widget.profile.maybe('qualifications'));
  late final List<_Certificate> _list = [for (final c in widget.profile.list('certifications')) _of(c)];

  static _Certificate _of([Json? c]) => (name: TextEditingController(text: c?.maybe('name')), issuer: TextEditingController(text: c?.maybe('issuer')), year: TextEditingController(text: c?.maybeWhole('year')?.toString()));
  static void _drop(_Certificate c) {
    c.name.dispose();
    c.issuer.dispose();
    c.year.dispose();
  }

  @override
  void dispose() {
    _qualifications.dispose();
    _list.forEach(_drop);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t;
    return FormScreen(
      title: t('Qualifications and certifications'),
      action: 'updateTechnicianCredentials',
      values: () => {'qualifications': _qualifications.text, 'certifications': [for (final c in _list) {'name': c.name.text, 'issuer': c.issuer.text, 'year': c.year.text}]},
      submit: t('Save changes'),
      done: t('Your profile has been saved.'),
      fields: (context, error) => [
        HandyField(label: t('Qualifications'), controller: _qualifications, error: error('qualifications'), lines: 3, max: 1000, example: t('NVQ level, VTA courses, apprenticeships, licences')),
        Text(t('Certifications'), style: context.text.titleLarge),
        Text(t('Shown as you enter them. Upload the certificate in Documents so our team can check it.'), style: context.text.bodySmall),
        gap12,
        for (final (i, c) in _list.indexed)
          Padding(
            key: ObjectKey(c.name),
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(
              child: Column(children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(child: HandyField(label: t('Certificate'), controller: c.name, error: error('certifications.$i.name'), max: 120, bottom: 14)),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: RoundButton(LucideIcons.trash2, label: t('Remove certification {index}', {'index': i + 1}), front: context.c.destructive, onPressed: () {
                      setState(() => _list.remove(c));
                      WidgetsBinding.instance.addPostFrameCallback((_) => _drop(c));
                    }),
                  ),
                ]),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 3, child: HandyField(label: t('Issued by'), controller: c.issuer, error: error('certifications.$i.issuer'), max: 120, bottom: 0)),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: HandyField(label: t('Year'), controller: c.year, error: error('certifications.$i.year'), digits: true, max: 4, bottom: 0)),
                ]),
              ]),
            ),
          ),
        if (_list.length < 10) HandyButton(t('Add certification'), look: Look.soft, icon: LucideIcons.plus, onPressed: () => setState(() => _list.add(_of()))),
      ],
    );
  }
}

/// Certificates and licences, seen only by the technician and Handy Ceylon.
class _Documents extends StatefulWidget {
  const _Documents({required this.profile});
  final Json profile;
  @override
  State<_Documents> createState() => _DocumentsState();
}

class _DocumentsState extends State<_Documents> {
  static const _most = 10;
  late final HandyApp _app = context.appNow;
  late final _files = Uploads(backend: _app.backend, folder: () => 'technicianDocuments/${_app.backend.uid}', max: 5, named: true)..addListener(_moved);
  bool _saving = false;

  /// A document counts once the website has it on the profile, so that is done as soon as it has arrived.
  Future<void> _moved() async {
    if (!mounted || _saving || _files.items.isEmpty || _files.busy || _files.values.isEmpty) return;
    _saving = true;
    final sent = [for (final i in _files.items) if (i.sent) i];
    final answer = await perform(context, 'addTechnicianDocuments', {'paths': [for (final i in sent) i.path]}, _app.t('Document added.'));
    _saving = false;
    if (!mounted) return;
    if (!answer.ok) {
      for (final i in sent) {
        unawaited(_app.api.act('discardDocument', {'path': i.path}));
      }
    }
    sent.forEach(_files.remove);
  }

  @override
  void dispose() {
    _files.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, own = widget.profile.list('documents'), first = widget.profile.list('applicationDocuments');
    Widget line(Json d, {bool mine = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Panel(
            radius: Corners.medium,
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
            onTap: d.maybe('url') == null ? null : () => launchUrl(Uri.parse(d.str('url')), mode: LaunchMode.inAppBrowserView),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(children: [
                Icon(LucideIcons.fileText, size: 20, color: context.c.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(d.str('name'), style: context.text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
                if (d.maybe('url') == null) Padding(padding: const EdgeInsets.only(right: 10), child: Text(t('Unavailable'), style: context.text.bodySmall)),
                if (mine)
                  RoundButton(LucideIcons.trash2, label: t('Remove {name}', {'name': d.str('name')}), front: context.c.destructive, onPressed: () async {
                    final sure = await sureAbout(context, title: t('Remove {name}', {'name': d.str('name')}), yes: t('Remove'));
                    if (sure && context.mounted) await perform(context, 'removeTechnicianDocument', {'path': d.str('path')});
                  }),
              ]),
            ),
          ),
        );
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('Supporting documents'), style: context.text.titleMedium),
        gap4,
        Text(t('Only you and Handy Ceylon administrators can open these files. Customers never see them.'), style: context.text.bodySmall),
        gap12,
        if (first.isNotEmpty) ...[Text(t('Reviewed with your application'), style: context.text.titleSmall), gap8, for (final d in first) line(d), gap8],
        Text(t('Added to your profile'), style: context.text.titleSmall),
        gap8,
        if (own.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t('No extra documents yet.'), style: context.text.bodyMedium)),
        for (final d in own) line(d, mine: true),
        gap4,
        if (own.length < _most) ...[UploadTiles(uploads: _files), gap8],
        Text(t('Certificates, licences or training records. PDF or image, up to 10 MB each, maximum {MAX_PROFILE_DOCUMENTS}.', {'MAX_PROFILE_DOCUMENTS': _most}), style: context.text.bodySmall),
      ]),
    );
  }
}
