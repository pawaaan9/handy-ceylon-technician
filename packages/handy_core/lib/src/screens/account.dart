import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../base/app.dart';
import '../base/backend.dart';
import '../base/format.dart';
import '../base/json.dart';
import '../base/theme.dart';
import '../widgets/ask.dart';
import '../widgets/basics.dart';
import '../widgets/fields.dart';
import '../widgets/loading.dart';
import '../widgets/media.dart';
import '../widgets/pages.dart';
import '../widgets/rich.dart';
import 'chat.dart';
import 'sign_in.dart';

/// What happened on the person's requests and jobs, newest first.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  static IconData iconOf(String type) => switch (type.split('_').first) {
        'message' => LucideIcons.messageCircle,
        'payment' || 'refund' || 'cash' || 'settlement' => LucideIcons.wallet,
        'visit' || 'offer' || 'reschedule' => LucideIcons.calendarCheck,
        'quote' || 'quotation' => LucideIcons.fileText,
        'support' || 'case' => LucideIcons.lifeBuoy,
        'review' => LucideIcons.star,
        'account' || 'application' || 'technician' => LucideIcons.userCheck,
        _ => LucideIcons.bell,
      };

  @override
  Widget build(BuildContext context) => SubPage(
        title: context.t('Notifications'),
        body: PagedList(
          screen: 'notifications',
          pageIn: 'page',
          separator: 10,
          header: (context, answer) => answer.whole('unread') == 0
              ? const SizedBox.shrink()
              : Align(
                  alignment: Alignment.centerRight,
                  child: TextLink(context.t('Mark all as read'), icon: LucideIcons.checkCheck, onTap: () {
                    final ids = [for (final i in (answer.child('page') ?? const {}).list('items')) if (!i.flag('read')) i.str('id')];
                    unawaited(perform(context, 'markNotificationsRead', {'ids': ids}));
                  }),
                ),
          empty: EmptyState(icon: LucideIcons.bell, title: context.t('No notifications yet'), body: context.t('Updates on your requests and jobs appear here.')),
          item: (context, n) => Panel(
            onTap: () {
              if (!n.flag('read')) unawaited(perform(context, 'markNotificationsRead', {'ids': [n.str('id')]}));
              unawaited(openLink(context, n.maybe('link')));
            },
            color: n.flag('read') ? null : context.c.accent,
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(iconOf(n.str('type')), size: 21, color: toneOf(context, Tone.brand).text),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(n.str('title'), style: context.text.titleMedium),
                  if (n.maybe('body') != null) Text(n.str('body'), style: context.text.bodyMedium),
                  const SizedBox(height: 4),
                  Text(formatAgo(n.time('createdAt')!, context.app.t), style: context.text.bodySmall),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// One line of a menu.
class MenuLine extends StatelessWidget {
  const MenuLine({super.key, required this.icon, required this.label, this.detail, this.onTap, this.tag, this.danger = false});
  final IconData icon;
  final String label;
  final String? detail;
  final Widget? tag;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: danger ? toneOf(context, Tone.danger).back : c.accent, borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 19, color: danger ? c.destructive : toneOf(context, Tone.brand).text)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: context.text.titleMedium!.copyWith(color: danger ? c.destructive : null)),
              if (detail != null) Text(detail!, style: context.text.bodySmall),
            ]),
          ),
          if (tag != null) tag!,
          if (onTap != null && !danger) Icon(LucideIcons.chevronRight, size: 18, color: c.mutedForeground),
        ]),
      ),
    );
  }
}

/// Lines grouped in one card.
class MenuCard extends StatelessWidget {
  const MenuCard(this.lines, {super.key});
  final List<Widget> lines;
  @override
  Widget build(BuildContext context) => Panel(
        padding: EdgeInsets.zero,
        child: Column(children: [for (final (i, line) in lines.indexed) ...[if (i > 0) const Divider(indent: 70), line]]),
      );
}

/// Language, look, sign-in and the legal pages: the end of both apps' Account tab.
class SettingsPart extends StatelessWidget {
  const SettingsPart({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    const looks = {ThemeMode.system: 'Same as your phone', ThemeMode.light: 'Light', ThemeMode.dark: 'Dark'};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(context.t('Settings')),
      MenuCard([
        MenuLine(icon: LucideIcons.languages, label: context.t('Language'), detail: app.lang.label, onTap: () => chooseLanguage(context)),
        MenuLine(
          icon: LucideIcons.sunMoon,
          label: context.t('Appearance'),
          detail: context.t(looks[app.look]!),
          onTap: () async {
            final picked = await pickFrom<ThemeMode>(context, title: app.t('Appearance'), choices: [for (final e in looks.entries) (value: e.key, label: app.t(e.value))], value: app.look);
            if (picked != null) await app.setLook(picked);
          },
        ),
        if (app.user.maybe('email') != null)
          MenuLine(
            icon: LucideIcons.keyRound,
            label: context.t('Change your password'),
            detail: context.t('We email you a link to choose a new one.'),
            onTap: () => ask(context, title: app.t('Change your password'), intro: app.t("We'll send a link to {email}.", {'email': app.user.str('email')}), action: 'requestPasswordReset', values: {'email': app.user.str('email')}, submit: app.t('Send reset link'), done: app.t('Check your email')),
          ),
        MenuLine(icon: LucideIcons.fileText, label: context.t('Terms of Service'), onTap: () => openSite(context, '/terms')),
        MenuLine(icon: LucideIcons.shield, label: context.t('Privacy Policy'), onTap: () => openSite(context, '/privacy')),
        MenuLine(
          icon: LucideIcons.logOut,
          label: context.t('Log out'),
          danger: true,
          onTap: () async {
            final sure = await sureAbout(context, title: app.t('Log out?'), body: app.t("You'll need your password or an SMS code to log in again."), yes: app.t('Log out'));
            if (sure) await app.signOut();
          },
        ),
      ]),
    ]);
  }
}

Future<bool> sureAbout(BuildContext context, {required String title, String? body, required String yes, bool danger = true}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title, style: context.text.titleLarge),
        content: body == null ? null : Text(body, style: context.text.bodyMedium),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(yes, style: TextStyle(color: danger ? context.c.destructive : null, fontWeight: FontWeight.w700))),
        ],
      ),
    ) ??
    false;

/// The person's photo with a button to change it.
class PhotoEditor extends StatefulWidget {
  const PhotoEditor({super.key, this.size = 104, this.onColour = false});
  final double size;
  final bool onColour;
  @override
  State<PhotoEditor> createState() => _PhotoEditorState();
}

class _PhotoEditorState extends State<PhotoEditor> {
  bool _busy = false;

  Future<void> _change() async {
    final app = context.appNow;
    final has = app.user.maybe('photoURL') != null;
    final what = has ? await pickFrom<String>(context, title: app.t('Profile photo'), choices: [(value: 'new', label: app.t('Choose another photo')), (value: 'remove', label: app.t('Remove photo'))]) : 'new';
    if (what == null || !mounted) return;
    if (what == 'remove') {
      setState(() => _busy = true);
      final answer = await perform(context, 'removeProfilePhoto');
      if (answer.ok) await app.refreshUser();
      if (mounted) setState(() => _busy = false);
      return;
    }
    final picked = await pickFiles(context, allowed: Allowed.photos, several: false);
    if (picked.isEmpty || !mounted) return;
    final cut = await open<File>(context, PhotoCropper(picked.first.file), modal: true);
    if (cut == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final path = 'avatars/${app.backend.uid}/${newKey()}.png';
      await app.backend.upload(path, cut, 'image/png').done;
      if (!mounted) return;
      final answer = await perform(context, 'setProfilePhoto', path);
      if (answer.ok) await app.refreshUser();
    } on Exception {
      if (mounted) say(context, app.t('Something went wrong. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.app.user, c = context.c;
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(children: [
        Positioned.fill(child: Avatar(name: user.str('displayName'), photo: user.maybe('photoURL'), size: widget.size, ring: widget.onColour ? c.highlight : null)),
        if (_busy) const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(color: Colors.black45, shape: BoxShape.circle), child: Center(child: CircularProgressIndicator(color: Colors.white)))),
        Positioned(right: 0, bottom: 0, child: RoundButton(LucideIcons.camera, size: 38, label: context.t('Change photo'), back: widget.onColour ? Colors.white : c.primary, front: widget.onColour ? HandyColors.light.brand : c.onPrimary, onPressed: _busy ? null : _change)),
      ]),
    );
  }
}

/// Asks for a confirmed email address when there isn't one: PayHere's receipts and applications need it.
class EmailNote extends StatelessWidget {
  const EmailNote({super.key, this.bottom = 16});
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final app = context.app, email = app.user.maybe('email');
    if (email != null && app.user.flag('emailVerified')) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Note(
        email == null ? context.t('Add your email address to get receipts and updates.') : context.t('Confirm {email} so we can reach you.', {'email': email}),
        tone: Tone.warning,
        icon: LucideIcons.mail,
        action: context.t(email == null ? 'Add email' : 'Verify email'),
        onAction: () => open(context, email == null ? const AddEmailScreen() : const VerifyEmailScreen()),
      ),
    );
  }
}

class VerifyEmailScreen extends StatelessWidget {
  const VerifyEmailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final email = context.app.user.str('email');
    return SubPage(
      title: context.t('Verify email'),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Centered(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Icon(LucideIcons.mailCheck, size: 44, color: context.c.primary),
            gap16,
            Rich(context.t('We sent a verification link to <b>{email}</b>. Open it on any device, then come back here.', {'email': email}), align: TextAlign.center, style: context.text.bodyLarge),
            gap24,
            ActButton(context.t("I've verified my email"), act: () async {
              final app = context.appNow;
              await app.backend.token(fresh: true).catchError((_) => null);
              await app.refreshUser();
              if (!context.mounted) return;
              if (app.user.flag('emailVerified')) {
                say(context, app.t('Email verified'));
                app.changed();
                Navigator.pop(context);
              } else {
                say(context, app.t("We haven't received your confirmation yet. Open the link in the email, then try again."));
              }
            }),
            gap12,
            ActButton(context.t('Resend email'), look: Look.outline, act: () => perform(context, 'requestVerificationEmail', null, context.appNow.t("We've sent a new verification link to {email}.", {'email': email}))),
          ]),
        ),
      ]),
    );
  }
}

/// For accounts made with a mobile number only.
class AddEmailScreen extends StatefulWidget {
  const AddEmailScreen({super.key});
  @override
  State<AddEmailScreen> createState() => _AddEmailScreenState();
}

class _AddEmailScreenState extends State<AddEmailScreen> {
  final _email = TextEditingController(), _password = TextEditingController(), _again = TextEditingController();
  Map<String, String> _errors = const {};
  String? _error;

  Future<void> _go() async {
    final app = context.appNow, t = app.t;
    final strong = _password.text.length >= 8 && RegExp('[a-z]').hasMatch(_password.text) && RegExp('[A-Z]').hasMatch(_password.text) && RegExp(r'\d').hasMatch(_password.text);
    setState(() {
      _error = null;
      _errors = {
        if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(_email.text.trim())) 'email': t('Enter a valid email address'),
        if (!strong) 'password': t('At least 8 characters with uppercase, lowercase and a number.'),
        if (_password.text != _again.text) 'again': t('Passwords do not match'),
      };
    });
    if (_errors.isNotEmpty) return;
    try {
      await app.backend.linkEmail(_email.text, _password.text);
      await app.backend.token(fresh: true);
      final answer = await app.api.act('syncLinkedEmail');
      await app.refreshUser();
      if (!mounted) return;
      if (!answer.ok) return setState(() => _error = answer.error);
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const VerifyEmailScreen()));
    } on SignInProblem catch (e) {
      if (mounted) setState(() => _error = t(e.message));
    }
  }

  @override
  Widget build(BuildContext context) => SubPage(
        title: context.t('Add email'),
        bottom: BottomBar(child: ActButton(context.t('Add email'), act: _go)),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Centered(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Note(_error!, tone: Tone.danger)),
              HandyField(label: context.t('Email address'), controller: _email, error: _errors['email'], keyboard: TextInputType.emailAddress),
              HandyField(label: context.t('Create a password'), controller: _password, error: _errors['password'], secret: true, hint: context.t('Lets you log in with email too. At least 8 characters with upper- and lowercase and a number.')),
              HandyField(label: context.t('Confirm password'), controller: _again, error: _errors['again'], secret: true, action: TextInputAction.done),
            ]),
          ),
        ]),
      );
}
