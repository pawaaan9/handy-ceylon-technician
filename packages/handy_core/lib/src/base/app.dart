import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'backend.dart';
import 'catalogue.dart';
import 'config.dart';
import 'json.dart';
import 'outbox.dart';
import 'translator.dart';

enum Stage {
  starting,

  /// The website couldn't be reached at the start.
  offline,
  signedOut,

  /// Signed in with Google or a mobile number, without a name yet.
  unfinished,

  /// In the customer app with a technician's account.
  otherApp,
  ready,
}

/// Everything the whole app shares: who is signed in, the language, the look, and what's new.
class HandyApp extends ChangeNotifier {
  HandyApp({required this.kind, required this.config, required this.backend, required this.prefs, Api? api, Future<Translator> Function(Lang)? words})
      : _words = words ?? Translator.load {
    this.api = api ?? Api(config: config, token: backend.token, language: () => lang.name, offline: () => t('Network error. Check your connection and try again.'));
    this.api.onSignedOut = (message) => signOut(notice: message);
    outbox.onAccepted = (m) => watching == m.chat ? null : changed();
  }

  final AppKind kind;
  final AppConfig config;
  final Backend backend;
  final SharedPreferences prefs;
  late final Api api;
  final Future<Translator> Function(Lang) _words;

  /// Messages this person wrote that aren't in their conversation yet.
  late final Outbox outbox = Outbox(act: (name, values) => api.act(name, values), uid: () => backend.uid);

  /// The screen for one of the website's addresses, such as a notification's "/customer/bookings/ID".
  Widget? Function(String link)? pageFor;

  bool get isCustomer => kind == AppKind.customer;

  Translator t = Translator.english;
  Lang get lang => t.lang;
  ThemeMode look = ThemeMode.system;
  Stage stage = Stage.starting;

  /// uid, email, emailVerified, role, displayName, phoneNumber, photoURL
  Json user = const {};
  String? applicationStatus;

  /// Shown once on the sign-in screen: why the person was signed out.
  String? notice;

  // ── Starting ────────────────────────────────────────────────────────────

  Future<void> start() async {
    look = ThemeMode.values.asNameMap()[prefs.getString('look')] ?? ThemeMode.system;
    final saved = Lang.of(prefs.getString('lang'));
    final phones = PlatformDispatcher.instance.locales.map((l) => Lang.of(l.languageCode)).nonNulls;
    t = await _words(saved ?? phones.firstOrNull ?? Lang.en);
    if (backend.uid == null) return _go(Stage.signedOut);
    await enter();
  }

  /// After every sign-in and every start: who this is, and in which language.
  Future<void> enter() async {
    if (stage != Stage.signedOut) _go(Stage.starting);
    final answer = await api.act('startSession', {'picked': prefs.getString('picked')});
    if (!answer.ok) {
      if (answer.code == 'offline') return _go(Stage.offline);
      if (backend.uid != null) await signOut(notice: answer.error);
      return;
    }
    final session = answer.json;
    user = session.child('user') ?? const {};
    applicationStatus = session.maybe('applicationStatus');
    _serverUnread = session.whole('unread');
    // A role was just written into the sign-in, and the database rules go by it.
    if (session.flag('refreshToken')) await backend.token(fresh: true).catchError((_) => null);
    final language = Lang.of(session.maybe('language'));
    if (language != null && language != lang) t = await _words(language);
    await prefs.setString('lang', lang.name);
    await prefs.remove('picked');
    notice = null;
    final role = user.maybe('role');
    _go(role == null ? Stage.unfinished : isCustomer && role == 'technician' ? Stage.otherApp : Stage.ready);
    _listen();
  }

  void _go(Stage next) {
    stage = next;
    notifyListeners();
  }

  /// The account changed (name, photo, email): read it again without leaving the screen.
  Future<void> refreshUser() async {
    final answer = await api.act('startSession');
    if (!answer.ok) return;
    user = answer.json.child('user') ?? user;
    final before = applicationStatus;
    applicationStatus = answer.json.maybe('applicationStatus');
    if (answer.json.flag('refreshToken')) await backend.token(fresh: true).catchError((_) => null);
    notifyListeners();
    if (before != applicationStatus) changed();
  }

  Future<void> signOut({String? notice}) async {
    await _live?.cancel();
    _again?.cancel();
    _live = null;
    notices = null;
    outbox.clear();
    _newest = null;
    user = const {};
    applicationStatus = null;
    this.notice = notice;
    await backend.signOut();
    _go(Stage.signedOut);
  }

  // ── Language and look ───────────────────────────────────────────────────

  Future<void> setLang(Lang next) async {
    if (next == lang) return;
    t = await _words(next);
    await prefs.setString('lang', next.name);
    notifyListeners();
    if (stage == Stage.ready || stage == Stage.otherApp) {
      unawaited(api.act('setLanguage', next.name));
      changed(); // what the website already sent is in the old language
    } else {
      await prefs.setString('picked', next.name); // wins over the account's older choice
    }
  }

  Future<void> setLook(ThemeMode next) async {
    look = next;
    notifyListeners();
    await prefs.setString('look', next.name);
  }

  // ── Services ────────────────────────────────────────────────────────────

  Catalogue? catalogue;
  DateTime? _catalogueAt;

  /// The services on offer: kept for ten minutes, because nearly every screen names one.
  Future<Answer> readCatalogue() async {
    if (catalogue != null && DateTime.now().difference(_catalogueAt!).inMinutes < 10) return const Answer.ok(null);
    final answer = await api.see('catalogue');
    if (answer.ok) {
      catalogue = Catalogue(answer.json);
      _catalogueAt = DateTime.now();
    }
    return answer;
  }

  // ── News ────────────────────────────────────────────────────────────────

  /// Ticks when something may have changed. Screens on view read again; the others do when they are next shown.
  final ValueNotifier<int> news = ValueNotifier(0);
  void changed() => news.value++;

  /// Null until the live list is running: use the website's number.
  List<Notice>? notices;
  int _serverUnread = 0;
  int get unread => notices == null ? _serverUnread : notices!.where((n) => !_isWatched(n)).length;
  bool hasUnread(String conversationId) => unreadIn(conversationId) > 0;
  int unreadIn(String conversationId) => notices?.where((n) => n.type == 'message' && n.entityId == conversationId).firstOrNull?.count ?? 0;
  int get unreadChats => {for (final n in notices ?? const <Notice>[]) if (n.type == 'message' && !_isWatched(n)) n.entityId}.length;

  /// The conversation on screen: its messages aren't news.
  String? watching;
  bool _isWatched(Notice n) => n.type == 'message' && n.entityId != null && n.entityId == watching;

  /// The person has seen this conversation. Here it counts at once, without waiting for the website.
  Future<void> readChat(String conversationId) async {
    final before = notices;
    final after = notices = before?.where((n) => n.type != 'message' || n.entityId != conversationId).toList();
    if (before?.length != after?.length) notifyListeners();
    final answer = await api.act('markConversationRead', {'conversationId': conversationId});
    if (answer.ok || !identical(notices, after) || before?.length == after?.length) return;
    notices = before;
    notifyListeners();
  }

  /// New notifications while the app is open, for a banner.
  final StreamController<List<Notice>> _arrivals = StreamController.broadcast();
  Stream<List<Notice>> get arrivals => _arrivals.stream;

  StreamSubscription<List<Notice>>? _live;
  DateTime? _newest;
  Timer? _again;
  int _misses = 0;

  void _listen() {
    final uid = backend.uid;
    _live?.cancel();
    _again?.cancel();
    if (uid == null || user.maybe('role') == null) return;
    _live = backend.notices(uid).listen((list) {
      _misses = 0;
      final since = _newest;
      for (final n in list) {
        if (_newest == null || n.at.isAfter(_newest!)) _newest = n.at;
      }
      _newest ??= DateTime.fromMillisecondsSinceEpoch(0);
      notices = list;
      notifyListeners();
      // The first list is what was already waiting; only later ones are news.
      if (since == null) return;
      final arrived = [for (final n in list) if (n.at.isAfter(since) && !_isWatched(n)) n];
      if (arrived.isEmpty) return;
      _arrivals.add(arrived);
      if (arrived.any((n) => n.link == '/technician/dashboard' || n.link == '/technician/application')) {
        unawaited(refreshUser().then((_) => changed()));
      } else {
        changed();
      }
    }, onError: (Object error) {
      debugPrint('[news] live updates stopped: $error');
      notices = null;
      notifyListeners();
      // A stream that failed stays silent, so a new one is started.
      _again = Timer(Duration(seconds: const [3, 10, 30, 60][math.min(_misses++, 3)]), () {
        _listen();
        changed();
      });
    });
  }

  @override
  void dispose() {
    _live?.cancel();
    _again?.cancel();
    outbox.dispose();
    _arrivals.close();
    news.dispose();
    super.dispose();
  }
}

class HandyScope extends InheritedNotifier<HandyApp> {
  const HandyScope({super.key, required HandyApp app, required super.child}) : super(notifier: app);
}

extension HandyAccess on BuildContext {
  /// The app's shared state; the widget is built again when it changes.
  HandyApp get app => dependOnInheritedWidgetOfExactType<HandyScope>()!.notifier!;

  /// The same, for use in a tap or another callback.
  HandyApp get appNow => getInheritedWidgetOfExactType<HandyScope>()!.notifier!;

  String t(String text, [Map<String, Object>? values]) => app.t(text, values);
  String tn(int count, String one, String many, [Map<String, Object>? values]) => app.t.n(count, one, many, values);
}
