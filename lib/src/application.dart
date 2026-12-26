import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'form.dart';

/// For someone with an account who hasn't applied yet.
class ApplyPage extends StatelessWidget {
  const ApplyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app, t = app.t, ready = app.user.maybe('email') != null && app.user.flag('emailVerified');
    return BrandPage(
      onRefresh: app.refreshUser,
      backdrop: const Streets(),
      top: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const HandyMark(height: 86, onColour: true),
          const SizedBox(width: 11),
          Expanded(child: Text('Handy Ceylon', style: context.text.titleLarge!.copyWith(color: Colors.white))),
          const LanguageButton(onColour: true),
        ]),
        const SizedBox(height: 28),
        Headline(t('Become a'), t('verified technician')),
        gap8,
        Text(t('Join Handy Ceylon as a verified technician and receive home-service requests in the districts you choose.'), style: context.text.bodyMedium!.copyWith(color: Colors.white.withValues(alpha: 0.88))),
      ]),
      children: [
        for (final (i, icon, title, body) in [
          (1, LucideIcons.filePen, t('Tell us about your work'), t('Your experience, the services you offer and the districts you can travel to.')),
          (2, LucideIcons.shieldCheck, t('We check your details'), t('Our team reviews every application before technician tools unlock.')),
          (3, LucideIcons.briefcaseBusiness, t('Start taking jobs'), t('Accept urgent jobs, offer visits and send quotations from this app.')),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 46, height: 46, decoration: BoxDecoration(color: context.c.accent, shape: BoxShape.circle), child: Icon(icon, size: 21, color: toneOf(context, Tone.brand).text)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$i. $title', style: context.text.titleMedium),
                    Text(body, style: context.text.bodySmall),
                  ]),
                ),
              ]),
            ),
          ),
        gap4,
        if (!ready) const EmailNote(bottom: 12),
        if (!ready) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(t('We review applications and send decisions by email, so a verified email address is required.'), style: context.text.bodySmall)),
        HandyButton(t('Start your application'), trailing: LucideIcons.arrowRight, onPressed: ready ? () => open(context, const ApplicationForm(), modal: true) : null),
        const SettingsPart(),
      ],
    );
  }
}

/// Where an application stands, and what to do about it.
class ApplicationScreen extends StatelessWidget {
  const ApplicationScreen({super.key, this.first = false});

  /// The app's first page, rather than one opened from a notification.
  final bool first;

  @override
  Widget build(BuildContext context) => Loaded(
        screen: 'technician/application',
        frame: (context, state) => SubPage(title: context.t('Technician application'), body: state),
        builder: (context, data, refresh) {
          if (data == null) return const ApplyPage();
          return _Status(application: (data as Map).cast<String, dynamic>(), first: first, refresh: () async {
            await context.appNow.refreshUser();
            await refresh();
          });
        },
      );
}

class _Status extends StatelessWidget {
  const _Status({required this.application, required this.first, required this.refresh});
  final Json application;
  final bool first;
  final Future<void> Function() refresh;

  @override
  Widget build(BuildContext context) {
    final a = application, app = context.app, t = app.t, status = a.str('applicationStatus');
    void edit() => open(context, ApplicationForm(before: a), modal: true);
    final locked = status == 'pending' || status == 'under_review';
    final children = [
      ...switch (status) {
        'approved' => [
            Note(t('Your technician account is active.'), title: t("You're approved"), tone: Tone.success),
            if (first) ...[gap12, ActButton(t('Open my jobs'), act: app.enter)],
          ],
        'rejected' => [
            Note('${a.maybe('rejectionReason') ?? t('Please review your details and try again.')}\n\n${t('You can update your details or documents and resubmit. If you think this is a mistake, contact Handy Ceylon support from your registered email address.')}', title: t("Your application wasn't approved this time"), tone: Tone.danger),
            gap12,
            HandyButton(t('Update and resubmit'), icon: LucideIcons.pencil, onPressed: edit),
          ],
        'info_requested' => [
            Note('${a.maybe('requestedInformation') ?? t('Please add the documents our team asked for.')}\n\n${t('Your application is paused until you resubmit it. Upload the documents (or update your details) and send it back for review.')}', title: t('We need a little more from you'), tone: Tone.warning, icon: LucideIcons.filePlus2),
            gap12,
            HandyButton(t('Add documents and resubmit'), icon: LucideIcons.filePlus2, onPressed: edit),
          ],
        _ => [Note(t("We'll let you know here and by email when a decision is made. Technician tools unlock only after approval."), title: t("We're reviewing your application"), icon: LucideIcons.hourglass)],
      },
      SectionTitle(t('Progress')),
      Panel(child: _Progress(application: a)),
      SectionTitle(t('Your details')),
      Panel(
        child: WithCatalogue(
          waiting: const SizedBox(height: 200),
          builder: (context, catalogue) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row2(t('Mobile'), formatMobile(a.str('phoneNumber'))),
            Row2(t('Experience'), t.n(a.whole('yearsOfExperience'), '{n} year', '{n} years')),
            Row2(t('Services'), [for (final id in a.strings('serviceCategoryIds')) t(catalogue.category(id)?.str('name') ?? id)].join(', ')),
            Row2(t('Based in'), placeText(context, a)),
            Row2(t('Service areas'), [for (final d in a.strings('serviceAreas')) t(d)].join(', ')),
            Row2(t('Documents'), t('{count} attached', {'count': a.strings('qualificationDocumentPaths').length})),
            if (locked) Padding(padding: const EdgeInsets.only(top: 10), child: IconLine(LucideIcons.lock, t('Details are locked while under review.'))),
          ]),
        ),
      ),
      if (first) const SettingsPart(),
    ];
    if (!first) {
      return SubPage(
        title: t('Technician application'),
        body: RefreshIndicator(onRefresh: refresh, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(20), children: [Centered(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))])),
      );
    }
    return BrandPage(
      onRefresh: refresh,
      backdrop: const Streets(),
      top: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(t('Technician application'), style: context.text.bodyMedium!.copyWith(color: Colors.white.withValues(alpha: 0.85)))),
          RoundButton(LucideIcons.bell, front: Colors.white, dot: app.unread > 0, label: t('Notifications'), onPressed: () => open(context, const NotificationsScreen())),
          const LanguageButton(onColour: true),
        ]),
        gap12,
        Row(children: [
          Avatar(name: a.str('displayName'), photo: app.user.maybe('photoURL'), size: 64, ring: context.c.highlight),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.str('displayName'), style: context.text.headlineSmall!.copyWith(color: Colors.white)),
              const SizedBox(height: 6),
              Tag(t(applicationStatusLabels[status] ?? ''), tone: applicationStatusTones[status] ?? Tone.neutral),
            ]),
          ),
        ]),
      ]),
      children: children,
    );
  }
}

/// Sent, being checked, decided.
class _Progress extends StatelessWidget {
  const _Progress({required this.application});
  final Json application;

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, status = application.str('applicationStatus'), reviewed = application.time('reviewedAt');
    final on = reviewed == null ? '' : ' · ${formatDate(reviewed, t.lang)}', decided = status == 'approved' || status == 'rejected';
    final steps = [
      (done: true, title: t('Application submitted'), detail: formatDate(application.time('submittedAt')!, t.lang)),
      (
        done: status != 'pending',
        title: t('Under review'),
        detail: switch (status) {
          'pending' => t('Waiting for a reviewer'),
          'info_requested' => t('More documents requested{value}', {'value': on}),
          _ => t(decided ? 'Documents and details checked' : 'Our team is checking your details'),
        },
      ),
      (done: decided, title: t('Decision'), detail: decided ? '${t(applicationStatusLabels[status]!)}$on' : t(status == 'info_requested' ? 'Waiting for your updated application' : 'Waiting for a decision')),
    ];
    return Column(children: [
      for (final (i, s) in steps.indexed)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Column(children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: s.done ? context.c.primary : context.c.muted, shape: BoxShape.circle),
                child: Icon(s.done ? LucideIcons.check : LucideIcons.clock, size: 15, color: s.done ? context.c.onPrimary : context.c.mutedForeground),
              ),
              if (i < steps.length - 1) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 3), color: steps[i + 1].done ? context.c.primary : context.c.border)),
            ]),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 2, bottom: i < steps.length - 1 ? 18 : 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.title, style: context.text.titleMedium),
                  Text(s.detail, style: context.text.bodySmall),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }
}

/// Applying in four short steps; also for sending it again with more.
class ApplicationForm extends StatefulWidget {
  const ApplicationForm({super.key, this.before});

  /// What was sent last time.
  final Json? before;
  @override
  State<ApplicationForm> createState() => _ApplicationFormState();
}

class _ApplicationFormState extends State<ApplicationForm> {
  static const _steps = 4;

  /// The website's names for the fields, by the step they are asked in.
  static const _fieldsOf = [
    ['photo', 'fullName', 'phoneNumber'],
    ['yearsOfExperience', 'professionalIntroduction', 'serviceCategoryIds', 'skills', 'qualifications'],
    ['district', 'city', 'serviceAreas'],
    ['qualificationDocumentPaths'],
  ];

  late final HandyApp _app = context.appNow;
  late final Json _before = widget.before ?? const {};
  late final _name = TextEditingController(text: _before.maybe('displayName') ?? _app.user.str('displayName'));
  late final _phone = TextEditingController(text: formatMobile(_before.maybe('phoneNumber') ?? _app.user.maybe('phoneNumber')));
  late final _intro = TextEditingController(text: _before.maybe('professionalIntroduction'));
  late final _years = TextEditingController(text: widget.before == null ? '' : '${_before.whole('yearsOfExperience')}');
  late final _skills = TextEditingController(text: _before.strings('skills').join(', '));
  late final _qualifications = TextEditingController(text: _before.maybe('qualifications'));
  late final _city = TextEditingController(text: _before.maybe('city'));
  late Set<String> _services = _before.strings('serviceCategoryIds').toSet(), _areas = _before.strings('serviceAreas').toSet();
  late String? _district = _before.maybe('district');
  late final List<String> _sent = [..._before.strings('qualificationDocumentPaths')];
  late final _files = Uploads(backend: _app.backend, folder: () => 'technicianDocuments/${_app.backend.uid}', max: 5, named: true)..addListener(() => mounted ? setState(() {}) : null);

  final _page = ScrollController();
  Map<String, String> _errors = {};
  String? _error;
  int _step = 0;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _intro, _years, _skills, _qualifications, _city, _page]) {
      c.dispose();
    }
    _files.dispose();
    super.dispose();
  }

  /// The same rules as the website, so nobody finds out at the very end.
  Map<String, String> _check(int step) {
    final t = _app.t, years = int.tryParse(_years.text.trim());
    return switch (step) {
      0 => {
          if (_app.user.maybe('photoURL') == null) 'photo': t('Add a profile photo before applying.'),
          if (_name.text.trim().length < 2) 'fullName': t('Enter your full name'),
          if (!RegExp(r'^(?:\+?94|0)?7\d{8}$').hasMatch(_phone.text.replaceAll(RegExp(r'[\s-]'), ''))) 'phoneNumber': t('Enter a valid Sri Lankan mobile number, e.g. 077 123 4567'),
        },
      1 => {
          if (years == null) 'yearsOfExperience': t('Enter your years of experience') else if (years > 60) 'yearsOfExperience': t('Enter 60 or fewer'),
          if (_intro.text.trim().length < 50) 'professionalIntroduction': t('Write at least 50 characters about your experience'),
          if (_services.isEmpty) 'serviceCategoryIds': t('Choose at least one service'),
          if (_skills.text.trim().length < 2) 'skills': t('List at least one skill'),
        },
      2 => {
          if (_district == null) 'district': t('Select a district'),
          if (_city.text.trim().length < 2) 'city': t('Enter your city or town'),
          if (_areas.isEmpty) 'serviceAreas': t('Choose at least one district'),
        },
      _ => const {},
    };
  }

  void _go(int step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      _error = null;
    });
    if (_page.hasClients) _page.jumpTo(0);
  }

  /// What was wrong is being put right.
  void _typed(String field) => _errors.containsKey(field) ? setState(() => _errors.remove(field)) : null;

  void _next() {
    final wrong = _check(_step);
    setState(() => _errors = {...wrong});
    if (wrong.isNotEmpty) return say(context, wrong.values.first);
    _go(_step + 1);
  }

  void _back() => _step == 0 ? Navigator.of(context).pop() : _go(_step - 1);

  Future<void> _send() async {
    final t = _app.t;
    if (_files.busy) return say(context, t('Wait for your files to finish uploading.'));
    if (_files.failed) return say(context, t("Some files didn't upload. Try them again or remove them."));
    if (_sent.length + _files.items.length > 5) return say(context, t('Attach up to {max} files', {'max': 5}));
    setState(() {
      _busy = true;
      _error = null;
    });
    final answer = await _app.api.act('submitTechnicianApplication', {
      'fullName': _name.text,
      'phoneNumber': _phone.text,
      'professionalIntroduction': _intro.text,
      'yearsOfExperience': _years.text,
      'serviceCategoryIds': [..._services],
      'skills': _skills.text,
      'qualifications': _qualifications.text,
      'serviceAreas': [..._areas],
      'district': _district ?? '',
      'city': _city.text,
      'qualificationDocumentPaths': [..._sent, for (final f in _files.values) f.str('storagePath')],
    });
    if (!mounted) return;
    if (answer.ok) {
      Navigator.of(context).pop();
      await _app.refreshUser();
      _app.changed();
      return;
    }
    final at = _fieldsOf.indexWhere((fields) => answer.fieldErrors.keys.any((k) => fields.contains(k.split('.').first)));
    setState(() {
      _busy = false;
      _errors = {for (final e in answer.fieldErrors.entries) e.key.split('.').first: e.value};
      if (at >= 0) _step = at;
      _error = answer.error;
    });
    if (_page.hasClients) _page.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.app.t, asked = _before.maybe('requestedInformation') ?? _before.maybe('rejectionReason');
    final titles = [t('Your details'), t('Tell us about your work'), t('Where you work'), t('Supporting documents')];
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (left, _) => left ? null : _back(),
      child: SubPage(
        title: t('Technician application'),
        close: _step == 0,
        onBack: _back,
        bottom: BottomBar(
          child: _step < _steps - 1
              ? HandyButton(t('Continue'), trailing: LucideIcons.arrowRight, onPressed: _next)
              : HandyButton(t(_busy ? 'Submitting…' : widget.before == null ? 'Submit application' : 'Resubmit application'), busy: _busy, onPressed: _busy ? null : _send),
        ),
        body: SingleChildScrollView(
          controller: _page,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          child: Centered(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              StepBar(count: _steps, done: _step + 1),
              gap16,
              Text(titles[_step], style: context.text.headlineSmall),
              Text(t('Step {step} of {count}', {'step': _step + 1, 'count': _steps}), style: context.text.bodySmall),
              gap16,
              if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Note(_error!, tone: Tone.danger)),
              if (asked != null) Padding(padding: const EdgeInsets.only(bottom: 18), child: Note(asked, title: t('What our team asked you to add'), tone: Tone.warning)),
              ...switch (_step) { 0 => _you(), 1 => _work(), 2 => _where(), _ => _documents() },
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _you() {
    final t = _app.t;
    return [
      const Center(child: PhotoEditor()),
      gap12,
      Text(
        _errors['photo'] ?? t('Add a clear profile photo so customers can recognise you.'),
        textAlign: TextAlign.center,
        style: context.text.bodySmall!.copyWith(color: _errors['photo'] == null ? null : context.c.destructive),
      ),
      gap24,
      HandyField(label: t('Full name'), controller: _name, error: _errors['fullName'], onChanged: (_) => _typed('fullName'), capital: TextCapitalization.words, autofill: const [AutofillHints.name]),
      HandyField(label: t('Mobile number'), controller: _phone, error: _errors['phoneNumber'], onChanged: (_) => _typed('phoneNumber'), keyboard: TextInputType.phone, example: '077 123 4567', hint: t("Shared with a customer only while you're assigned to their job."), autofill: const [AutofillHints.telephoneNumber]),
      Row2(t('Email address'), _app.user.str('email')),
    ];
  }

  List<Widget> _work() {
    final t = _app.t;
    return [
      WithCatalogue(
        waiting: const SizedBox(height: 160),
        builder: (context, catalogue) => ManyChips(
          label: t('Services you offer'),
          error: _errors['serviceCategoryIds'],
          choices: [for (final c in catalogue.categories) (value: c.str('id'), label: t(c.str('name')))],
          iconOf: (id) => categoryIcon(catalogue.category(id)?.maybe('icon')),
          chosen: _services,
          onChanged: (v) => setState(() {
            _services = v;
            _errors.remove('serviceCategoryIds');
          }),
        ),
      ),
      HandyField(label: t('Years of experience'), controller: _years, error: _errors['yearsOfExperience'], onChanged: (_) => _typed('yearsOfExperience'), digits: true),
      HandyField(
        label: t('Professional introduction'),
        controller: _intro,
        error: _errors['professionalIntroduction'], onChanged: (_) => _typed('professionalIntroduction'),
        lines: 5,
        max: 1000,
        hint: t("Describe the work you do and the kinds of jobs you're best at (50–1000 characters)."),
      ),
      HandyField(label: t('Skills'), controller: _skills, error: _errors['skills'], onChanged: (_) => _typed('skills'), example: t('e.g. PPR pipe fitting, inverter AC servicing, DB board wiring'), hint: t('Separate skills with commas.')),
      HandyField(label: '${t('Qualifications')} ${t('(optional)')}', controller: _qualifications, error: _errors['qualifications'], onChanged: (_) => _typed('qualifications'), lines: 2, max: 1000, example: t('NVQ level, VTA courses, apprenticeships, licences')),
    ];
  }

  List<Widget> _where() {
    final t = _app.t;
    return [
      PickField<String>(
        label: t('Home district'),
        placeholder: t('Select a district'),
        choices: districtChoices(context),
        value: _district,
        error: _errors['district'],
        onChanged: (v) => setState(() {
          _district = v;
          if (_areas.isEmpty) _areas = {v};
          _errors.remove('district');
        }),
      ),
      HandyField(label: t('City or town'), controller: _city, error: _errors['city'], onChanged: (_) => _typed('city'), capital: TextCapitalization.words, max: 60, autofill: const [AutofillHints.addressCity]),
      ManyChips(
        label: t('Districts you can travel to'),
        error: _errors['serviceAreas'],
        choices: districtChoices(context),
        chosen: _areas,
        onChanged: (v) => setState(() {
          _areas = v;
          _errors.remove('serviceAreas');
        }),
      ),
    ];
  }

  List<Widget> _documents() {
    final t = _app.t;
    return [
      Text(t('Optional: NVQ certificates, training records or trade licences. PDF or image, up to 10 MB each, maximum {MAX_APPLICATION_DOCUMENTS}. Only Handy Ceylon administrators can view them.', {'MAX_APPLICATION_DOCUMENTS': 5}), style: context.text.bodyMedium!.copyWith(color: context.c.mutedForeground)),
      gap16,
      for (final path in [..._sent])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Panel(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Row(children: [
              Icon(LucideIcons.fileCheck, size: 20, color: context.c.primary),
              const SizedBox(width: 12),
              Expanded(child: Text(t('Sent with your last application'), style: context.text.titleSmall)),
              RoundButton(LucideIcons.trash2, label: t('Remove'), front: context.c.destructive, onPressed: () => setState(() => _sent.remove(path))),
            ]),
          ),
        ),
      if (_sent.length < 5) UploadTiles(uploads: _files),
      if (_errors['qualificationDocumentPaths'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_errors['qualificationDocumentPaths']!, style: context.text.bodySmall!.copyWith(color: context.c.destructive))),
      gap24,
      Note(t("Our team reviews every application. You'll keep your customer account while we review.")),
    ];
  }
}
