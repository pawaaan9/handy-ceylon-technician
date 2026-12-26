import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'base/app.dart';
import 'base/backend.dart';
import 'base/config.dart';
import 'base/theme.dart';
import 'screens/chat.dart';
import 'screens/sign_in.dart';
import 'widgets/logo.dart';

/// Starts either app.
Future<void> runHandyApp({required AppKind kind, required WidgetBuilder welcome, required WidgetBuilder home, required Widget? Function(String link) pageFor}) async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final (font, name) in const [('Sora', 'Sora'), ('NotoSerifSinhala', 'Noto Serif Sinhala'), ('NotoSansTamil', 'Noto Sans Tamil')]) {
      yield LicenseEntryWithLineBreaks([name], await DefaultAssetBundle.of(WidgetsBinding.instance.rootElement!).loadString('packages/handy_core/assets/fonts/OFL-$font.txt'));
    }
  });
  final config = AppConfig.fromEnvironment();
  if (config.missing != null) return runApp(_NotSetUp(config.missing!));
  final app = HandyApp(kind: kind, config: config, backend: await FirebaseBackend.start(config), prefs: await SharedPreferences.getInstance())..pageFor = pageFor;
  unawaited(app.start());
  runApp(HandyRoot(app: app, welcome: welcome, home: home));
}

class HandyRoot extends StatefulWidget {
  const HandyRoot({super.key, required this.app, required this.welcome, required this.home});
  final HandyApp app;
  final WidgetBuilder welcome, home;
  @override
  State<HandyRoot> createState() => _HandyRootState();
}

class _HandyRootState extends State<HandyRoot> {
  final _navigator = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late Stage _stage;
  StreamSubscription<List<Notice>>? _arrivals;

  @override
  void initState() {
    super.initState();
    _stage = widget.app.stage; // now, not when it is first compared: by then it has changed
    widget.app.addListener(_moved);
    _arrivals = widget.app.arrivals.listen(_announce);
  }

  @override
  void dispose() {
    widget.app.removeListener(_moved);
    _arrivals?.cancel();
    super.dispose();
  }

  /// Signing in or out leaves no screen of the person before behind.
  void _moved() {
    if (widget.app.stage == _stage) return;
    _stage = widget.app.stage;
    _navigator.currentState?.popUntil((route) => route.isFirst);
    _messenger.currentState?.clearSnackBars();
  }

  void _announce(List<Notice> arrived) {
    // "We've received your request", right after sending one: the screen says so already.
    if (widget.app.api.justActed) return;
    final t = widget.app.t;
    final one = arrived.length <= 2 ? arrived.first : null;
    final link = one?.link;
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 5),
        persist: false,
        content: Text(one == null ? t('{count} new notifications', {'count': arrived.length}) : [t.message(one.title), if (one.body.isNotEmpty) t.message(one.body)].join('\n'), maxLines: 4, overflow: TextOverflow.ellipsis),
        action: link == null || widget.app.pageFor?.call(link) == null
            ? null
            : SnackBarAction(label: t('Open'), onPressed: () {
                final context = _navigator.currentContext;
                if (context != null) unawaited(openLink(context, link));
              }),
      ));
  }

  @override
  Widget build(BuildContext context) => HandyScope(
        app: widget.app,
        child: Builder(
          builder: (context) {
            final app = context.app;
            return MaterialApp(
              title: 'Handy Ceylon',
              debugShowCheckedModeBanner: false,
              navigatorKey: _navigator,
              scaffoldMessengerKey: _messenger,
              theme: handyTheme(Brightness.light),
              darkTheme: handyTheme(Brightness.dark),
              themeMode: app.look,
              locale: Locale(app.lang.name),
              supportedLocales: const [Locale('en'), Locale('si'), Locale('ta')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Builder(
                builder: (context) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: KeyedSubtree(
                    key: ValueKey(app.stage),
                    child: switch (app.stage) {
                      Stage.starting => const _Splash(),
                      Stage.offline => PauseScreen(icon: LucideIcons.wifiOff, title: context.t("You're offline"), body: context.t("We couldn't reach Handy Ceylon. Check your connection and try again."), action: context.t('Try again'), act: app.enter),
                      Stage.signedOut => app.notice == null ? Builder(builder: widget.welcome) : const SignInScreen(),
                      Stage.unfinished => const FinishScreen(),
                      Stage.otherApp => PauseScreen(icon: LucideIcons.hardHat, title: context.t('This is a technician account'), body: context.t('Use the Handy Ceylon Technician app for your jobs. To book a service, sign in with a customer account.')),
                      Stage.ready => Builder(builder: widget.home),
                    },
                  ),
                ),
              ),
            );
          },
        ),
      );
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: statusBar(onColour: false, dark: context.isDark),
        child: ColoredBox(
          color: context.c.background,
          // The logo is in the middle, where the phone's own start screen shows it.
          child: Stack(fit: StackFit.expand, children: [
            Center(child: HandyMark(height: context.app.isCustomer ? 124 : 150)),
            Center(child: Transform.translate(offset: const Offset(0, 122), child: SizedBox.square(dimension: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: context.c.primary)))),
          ]),
        ),
      );
}

/// Built without its settings: for whoever is building it.
class _NotSetUp extends StatelessWidget {
  const _NotSetUp(this.missing);
  final String missing;
  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: handyTheme(Brightness.light),
        home: Scaffold(body: SafeArea(child: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Missing settings: $missing.\n\nRun the app with --dart-define-from-file=config/live.json (see README.md).'))))),
      );
}
