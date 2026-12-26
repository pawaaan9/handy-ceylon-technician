import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../base/app.dart';
import '../base/backend.dart';
import '../base/format.dart';
import '../base/theme.dart';
import '../base/translator.dart';
import '../widgets/ask.dart';
import '../widgets/basics.dart';
import '../widgets/fields.dart';
import '../widgets/logo.dart';
import '../widgets/pages.dart';
import '../widgets/rich.dart';

Future<void> openSite(BuildContext context, String path) async {
  final url = context.appNow.config.site(path);
  if (!await launchUrl(url, mode: LaunchMode.inAppBrowserView) && context.mounted) say(context, context.appNow.t('Something went wrong. Please try again.'));
}

/// 077 123 4567, +94 77…, 77 123 4567 → +94771234567, or null when it isn't a Sri Lankan mobile number.
String? mobileNumber(String typed) {
  final digits = RegExp(r'^(?:\+94|0094|94|0)?(7\d{8})$').firstMatch(typed.replaceAll(RegExp(r'[\s()-]'), ''))?[1];
  return digits == null ? null : '+94$digits';
}

/// The first screen: what Handy Ceylon is, over a full-colour picture.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.start, required this.end, required this.body, required this.picture});
  final String start, end, body;
  final Widget picture;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: statusBar(onColour: true, dark: context.isDark),
      child: Scaffold(
        backgroundColor: c.brand,
        body: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 18, 16, 0),
                      child: Row(children: [
                        HandyMark(height: context.app.isCustomer ? 42 : 86, onColour: true),
                        const SizedBox(width: 11),
                        Expanded(child: Text('Handy Ceylon', style: context.text.titleLarge!.copyWith(color: Colors.white))),
                        const LanguageButton(onColour: true),
                      ]),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 34, 28, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Headline(start, end, size: 33, breakLine: true),
                      const SizedBox(height: 14),
                      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Text(body, style: context.text.bodyLarge!.copyWith(color: Colors.white.withValues(alpha: 0.86)))),
                    ]),
                  ),
                  const Spacer(),
                  Padding(padding: const EdgeInsets.symmetric(vertical: 22), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: ExcludeSemantics(child: picture)))),
                  const Spacer(),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(28, 0, 12, 24 + MediaQuery.paddingOf(context).bottom),
                        child: Align(alignment: Alignment.centerLeft, child: TextLink(context.t('Log in'), color: Colors.white, onTap: () => open(context, const SignInScreen()))),
                      ),
                    ),
                    Material(
                      color: c.background,
                      borderRadius: const BorderRadius.only(topLeft: Radius.circular(Corners.sheet)),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => open(context, const SignUpScreen()),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(42, 34, 36, 30 + MediaQuery.paddingOf(context).bottom),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(context.t('Get started'), style: context.text.titleLarge!.copyWith(color: c.primary, fontSize: 17)),
                            const SizedBox(width: 12),
                            Icon(LucideIcons.arrowRight, color: c.primary, size: 21),
                          ]),
                        ),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key, this.onColour = false});
  final bool onColour;

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: () => chooseLanguage(context),
        icon: Icon(LucideIcons.languages, size: 18, color: onColour ? Colors.white : context.c.primary),
        label: Text(context.app.lang.label, style: context.text.titleSmall!.copyWith(color: onColour ? Colors.white : context.c.primary)),
      );
}

Future<void> chooseLanguage(BuildContext context) async {
  final app = context.appNow;
  final picked = await pickFrom<Lang>(context, title: app.t('Language'), choices: [for (final l in Lang.values) (value: l, label: l.label)], value: app.lang);
  if (picked != null) await app.setLang(picked);
}

/// The coloured top and white sheet of the screens for signing in.
class _Entry extends StatelessWidget {
  const _Entry({required this.title, required this.body, required this.children});
  final String title, body;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => BrandPage(
        top: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (Navigator.of(context).canPop())
              Transform.translate(offset: const Offset(-10, 0), child: RoundButton(LucideIcons.chevronLeft, label: context.t('Back'), front: Colors.white, onPressed: () => Navigator.maybePop(context)))
            else
              Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: HandyMark(height: context.app.isCustomer ? 38 : 86, onColour: true)),
            const Spacer(),
            const LanguageButton(onColour: true),
          ]),
          const SizedBox(height: 14),
          Semantics(header: true, child: Text(title, style: context.text.headlineMedium!.copyWith(color: Colors.white))),
          const SizedBox(height: 6),
          Text(body, style: context.text.bodyMedium!.copyWith(color: Colors.white.withValues(alpha: 0.86))),
          const SizedBox(height: 8),
        ]),
        children: [AutofillGroup(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))],
      );
}

/// Keeps what every one of these forms needs: is it busy, and what went wrong.
mixin _Sending<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;
  Map<String, String> errors = const {};

  Future<void> send(Future<void> Function() work) async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
      errors = const {};
    });
    try {
      await work();
    } on SignInProblem catch (e) {
      if (!e.cancelled && mounted) error = context.appNow.t(e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget get problem => error == null || error!.isEmpty ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(bottom: 16), child: Note(error!, tone: Tone.danger));
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> with _Sending {
  final _email = TextEditingController(), _password = TextEditingController();

  Future<void> _go() => send(() async {
        final app = context.appNow;
        if (_email.text.trim().isEmpty || _password.text.isEmpty) {
          errors = {if (_email.text.trim().isEmpty) 'email': app.t('Enter your email address'), if (_password.text.isEmpty) 'password': app.t('Enter your password')};
          return;
        }
        await app.backend.signIn(_email.text, _password.text);
        TextInput.finishAutofillContext();
        await app.enter();
        if (mounted && app.stage == Stage.signedOut) error = app.notice;
      });

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return _Entry(
      title: context.t('Welcome back'),
      body: context.t(app.isCustomer ? 'Log in to manage your bookings, addresses and quotations.' : 'Log in to see job requests, visits and earnings.'),
      children: [
        if (app.notice != null && error == null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Note(app.notice!)),
        problem,
        HandyField(label: context.t('Email address'), controller: _email, error: errors['email'], keyboard: TextInputType.emailAddress, autofill: const [AutofillHints.username, AutofillHints.email]),
        HandyField(label: context.t('Password'), controller: _password, error: errors['password'], secret: true, action: TextInputAction.done, onDone: _go, autofill: const [AutofillHints.password], bottom: 4),
        Align(alignment: Alignment.centerRight, child: TextLink(context.t('Forgot password?'), onTap: () => open(context, ForgotScreen(email: _email.text)))),
        gap8,
        HandyButton(context.t('Log in'), busy: busy, onPressed: _go),
        const OtherWays(),
        gap16,
        Rich(context.t('New to Handy Ceylon? <a>Create an account</a>'), align: TextAlign.center, links: {'a': () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const SignUpScreen()))}),
      ],
    );
  }
}

/// Google and SMS, once the apps are set up for them.
class OtherWays extends StatefulWidget {
  const OtherWays({super.key});
  @override
  State<OtherWays> createState() => _OtherWaysState();
}

class _OtherWaysState extends State<OtherWays> with _Sending {
  @override
  Widget build(BuildContext context) {
    final config = context.app.config;
    if (!config.googleSignIn && !config.phoneSignIn) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Row(children: [const Expanded(child: Divider()), Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(context.t('or'), style: context.text.bodySmall)), const Expanded(child: Divider())]),
      ),
      problem,
      if (config.googleSignIn)
        HandyButton(
          context.t('Continue with Google'),
          look: Look.outline,
          busy: busy,
          onPressed: () => send(() async {
            final app = context.appNow;
            await app.backend.signInWithGoogle();
            await app.enter();
          }),
        ),
      if (config.googleSignIn && config.phoneSignIn) gap12,
      if (config.phoneSignIn) HandyButton(context.t('Continue with your mobile number'), icon: LucideIcons.smartphone, look: Look.outline, onPressed: () => open(context, const PhoneScreen())),
    ]);
  }
}

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> with _Sending {
  final _name = TextEditingController(), _email = TextEditingController(), _phone = TextEditingController(), _password = TextEditingController(), _again = TextEditingController();
  bool _terms = false;

  Future<void> _go() => send(() async {
        final app = context.appNow;
        final answer = await app.api.act('signUp', {'fullName': _name.text, 'email': _email.text, 'phoneNumber': _phone.text, 'password': _password.text, 'confirmPassword': _again.text, 'acceptTerms': _terms});
        if (!answer.ok) {
          errors = answer.fieldErrors;
          error = answer.error;
          return;
        }
        try {
          await app.backend.signIn(_email.text, _password.text);
          TextInput.finishAutofillContext();
          await app.enter();
        } on SignInProblem catch (e) {
          error = app.t("Your account was created, but we couldn't sign you in ({error}). Please log in.", {'error': app.t(e.message)});
        }
      });

  @override
  Widget build(BuildContext context) => _Entry(
        title: context.t('Create your account'),
        body: context.t(context.app.isCustomer ? 'Free to join. You pay only for work you approve.' : 'Create an account first. Then tell us about your skills, and we check your documents.'),
        children: [
          problem,
          HandyField(label: context.t('Full name'), controller: _name, error: errors['fullName'], capital: TextCapitalization.words, autofill: const [AutofillHints.name]),
          HandyField(label: context.t('Email address'), controller: _email, error: errors['email'], keyboard: TextInputType.emailAddress, autofill: const [AutofillHints.email]),
          HandyField(label: context.t('Mobile number'), controller: _phone, error: errors['phoneNumber'], hint: context.t('Sri Lankan mobile number.'), example: '077 123 4567', keyboard: TextInputType.phone, autofill: const [AutofillHints.telephoneNumber]),
          HandyField(label: context.t('Password'), controller: _password, error: errors['password'], secret: true, hint: context.t('At least 8 characters with uppercase, lowercase and a number.'), autofill: const [AutofillHints.newPassword]),
          HandyField(label: context.t('Confirm password'), controller: _again, error: errors['confirmPassword'], secret: true, action: TextInputAction.done, autofill: const [AutofillHints.newPassword]),
          TermsBox(value: _terms, error: errors['acceptTerms'], onChanged: (v) => setState(() => _terms = v)),
          gap16,
          HandyButton(context.t('Create account'), busy: busy, onPressed: _go),
          const OtherWays(),
          gap16,
          Rich(context.t('Already have an account? <a>Log in</a>'), align: TextAlign.center, links: {'a': () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const SignInScreen()))}),
        ],
      );
}

class TermsBox extends StatelessWidget {
  const TermsBox({super.key, required this.value, required this.onChanged, this.error});
  final bool value;
  final String? error;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Labelled(
        label: '',
        error: error,
        bottom: 0,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Checkbox.adaptive(value: value, onChanged: (v) => onChanged(v ?? false), activeColor: context.c.primary, semanticLabel: context.t('I agree to the Terms of Service and Privacy Policy.')),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 11),
              child: Rich(context.t('I agree to the <a>Terms of Service</a> and <a2>Privacy Policy</a2>.'), links: {'a': () => openSite(context, '/terms'), 'a2': () => openSite(context, '/privacy')}),
            ),
          ),
        ]),
      );
}

class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key, this.email = ''});
  final String email;
  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> with _Sending {
  late final _email = TextEditingController(text: widget.email);
  String? _sentTo;

  @override
  Widget build(BuildContext context) => _Entry(
        title: context.t(_sentTo == null ? 'Reset your password' : 'Check your email'),
        body: context.t(_sentTo == null ? "Enter the email you signed up with and we'll send you a reset link." : 'Then come back here to log in.'),
        children: _sentTo != null
            ? [
                Rich(context.t("If an account exists for <b>{sentTo}</b>, we've sent a link to reset your password. The link expires in 1 hour. Check your spam folder if you don't see it.", {'sentTo': _sentTo!}), style: context.text.bodyLarge),
                gap24,
                HandyButton(context.t('Log in'), onPressed: () => Navigator.pop(context)),
              ]
            : [
                problem,
                HandyField(label: context.t('Email address'), controller: _email, error: errors['email'], keyboard: TextInputType.emailAddress, autofill: const [AutofillHints.email], action: TextInputAction.done),
                HandyButton(
                  context.t('Send reset link'),
                  busy: busy,
                  onPressed: () => send(() async {
                    final answer = await context.appNow.api.act('requestPasswordReset', {'email': _email.text});
                    if (answer.ok) {
                      _sentTo = _email.text.trim();
                    } else {
                      errors = answer.fieldErrors;
                      if (errors.isEmpty) error = answer.error;
                    }
                  }),
                ),
              ],
      );
}

class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key});
  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> with _Sending {
  final _phone = TextEditingController(), _code = TextEditingController();
  Future<void> Function(String code)? _check;
  Timer? _clock;
  int _wait = 0;

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _sendCode() => send(() async {
        final app = context.appNow;
        final number = mobileNumber(_phone.text);
        if (number == null) {
          errors = {'phone': app.t('Enter a valid Sri Lankan mobile number, e.g. 077 123 4567')};
          return;
        }
        final check = await app.backend.sendCode(number);
        if (check == null) return app.enter(); // the phone read the SMS by itself
        _check = check;
        _wait = 30;
        _clock?.cancel();
        _clock = Timer.periodic(const Duration(seconds: 1), (clock) {
          if (--_wait <= 0) clock.cancel();
          if (mounted) setState(() {});
        });
      });

  @override
  Widget build(BuildContext context) => _Entry(
        title: context.t(_check == null ? 'Your mobile number' : 'Enter the code'),
        body: context.t("We'll text you a 6-digit code. Standard SMS rates may apply."),
        children: [
          problem,
          if (_check == null) ...[
            HandyField(label: context.t('Mobile number'), controller: _phone, error: errors['phone'], prefix: '+94', example: '77 123 4567', keyboard: TextInputType.phone, action: TextInputAction.done, onDone: _sendCode, autofill: const [AutofillHints.telephoneNumberNational]),
            HandyButton(context.t('Send code'), busy: busy, onPressed: _sendCode),
          ] else ...[
            Rich(context.t('Enter the code we sent to <b>{sentTo}</b>.', {'sentTo': formatMobile(mobileNumber(_phone.text))})),
            gap16,
            HandyField(label: context.t('Verification code'), controller: _code, error: errors['code'], digits: true, max: 6, autofocus: true, autofill: const [AutofillHints.oneTimeCode], action: TextInputAction.done),
            HandyButton(
              context.t('Verify and continue'),
              busy: busy,
              onPressed: () => send(() async {
                final app = context.appNow;
                if (_code.text.length != 6) {
                  errors = {'code': app.t('Enter the 6-digit code from the SMS')};
                  return;
                }
                await _check!(_code.text);
                await app.enter();
              }),
            ),
            gap8,
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextLink(context.t('Change number'), onTap: () => setState(() => _check = null)),
              if (_wait > 0) Text(context.t('Resend in {cooldown}s', {'cooldown': _wait}), style: context.text.bodySmall) else TextLink(context.t('Resend code'), onTap: _sendCode),
            ]),
          ],
        ],
      );
}

/// After Google or an SMS code: a name, a number and the terms.
class FinishScreen extends StatefulWidget {
  const FinishScreen({super.key});
  @override
  State<FinishScreen> createState() => _FinishScreenState();
}

class _FinishScreenState extends State<FinishScreen> with _Sending {
  final _name = TextEditingController(), _phone = TextEditingController();
  bool _terms = false;

  @override
  Widget build(BuildContext context) {
    final verified = context.app.user['phoneNumber'] as String?;
    return _Entry(
      title: context.t('Almost there'),
      body: context.t('Add your name so technicians and customers know who they are talking to.'),
      children: [
        problem,
        HandyField(label: context.t('Full name'), controller: _name, error: errors['fullName'], capital: TextCapitalization.words, autofill: const [AutofillHints.name]),
        if (verified != null)
          Labelled(label: context.t('Mobile number'), hint: context.t('Verified by SMS.'), child: Text(formatMobile(verified), style: context.text.titleMedium))
        else
          HandyField(label: context.t('Mobile number'), controller: _phone, error: errors['phoneNumber'], example: '077 123 4567', keyboard: TextInputType.phone, autofill: const [AutofillHints.telephoneNumber]),
        TermsBox(value: _terms, error: errors['acceptTerms'], onChanged: (v) => setState(() => _terms = v)),
        gap16,
        HandyButton(
          context.t('Finish setting up'),
          busy: busy,
          onPressed: () => send(() async {
            final app = context.appNow;
            final answer = await app.api.act('completeProfile', {'fullName': _name.text, 'phoneNumber': _phone.text, 'acceptTerms': _terms});
            if (answer.ok) return app.enter();
            errors = answer.fieldErrors;
            error = answer.error;
          }),
        ),
        gap8,
        Center(child: TextLink(context.t('Log out'), onTap: () => context.appNow.signOut())),
      ],
    );
  }
}

/// The website couldn't be reached, or this account belongs in the other app.
class PauseScreen extends StatelessWidget {
  const PauseScreen({super.key, required this.icon, required this.title, required this.body, this.action, this.act});
  final IconData icon;
  final String title, body;
  final String? action;
  final Future<void> Function()? act;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Centered(
                width: 420,
                child: Column(children: [
                  EmptyState(icon: icon, title: title, body: body),
                  if (action != null) ActButton(action!, act: act!),
                  gap8,
                  TextLink(context.t('Log out'), onTap: () => context.appNow.signOut()),
                ]),
              ),
            ),
          ),
        ),
      );
}
