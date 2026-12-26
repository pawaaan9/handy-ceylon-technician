/// Stand-ins for Firebase and the website, so the apps' screens can be tested without either.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Widget;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'handy_core.dart';

/// Signed in as nobody until [signIn], which accepts any password but "wrong".
class StandInBackend implements Backend {
  StandInBackend({this.uid, this.email});
  @override
  String? uid;
  @override
  String? email;

  /// What was sent to the person's own folders.
  final List<String> uploads = [];
  final StreamController<List<Notice>> news = StreamController.broadcast();
  final StreamController<List<Json>> chat = StreamController.broadcast();

  /// How many messages were asked for, each time a conversation was listened to.
  final List<int> listened = [];

  @override
  Future<String?> token({bool fresh = false}) async => uid == null ? null : 'token-of-$uid';
  @override
  Future<void> signIn(String email, String password) async {
    if (password == 'wrong') throw const SignInProblem('Incorrect email or password.');
    uid = 'person';
    this.email = email;
  }

  @override
  Future<void> signInWithGoogle() async => uid = 'person';
  @override
  Future<Future<void> Function(String code)?> sendCode(String e164) async => (code) async => uid = 'person';
  @override
  Future<void> linkEmail(String email, String password) async => this.email = email;
  @override
  Future<void> signOut() async => uid = email = null;
  @override
  Upload upload(String path, File file, String contentType) {
    uploads.add(path);
    return (done: Future.value(), progress: const Stream.empty(), cancel: () async {});
  }

  @override
  Stream<List<Notice>> notices(String uid) => news.stream;
  @override
  Stream<List<Json>> messages(String conversationId, {int limit = 50}) {
    listened.add(limit);
    return chat.stream;
  }
}

/// The website's answers, as recorded: `{"session": …, "screens": {"technician/job?id=…": …}}`.
class StandInSite {
  StandInSite(Json recorded) : session = recorded.child('session') ?? const {}, screens = {...?recorded.child('screens')};

  final Json session;
  final Json screens;

  /// What the app asked the website to do, in order.
  final List<({String name, Object? values})> done = [];

  /// Actions to refuse, with the message to give.
  final Map<String, String> refuse = {};

  /// What an action gives back, for those that give something back.
  final Map<String, Json> gives = {};

  /// Holds back the answer to an action until this completes.
  Future<void>? slow;

  /// As if there were no connection.
  bool offline = false;

  late final http.Client client = MockClient((request) async {
    if (offline) throw const SocketException('offline');
    http.Response say(Object body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json; charset=utf-8'});
    final [kind, ...rest] = request.url.pathSegments.skip(3).toList(); // api/apps/v1/…
    final name = rest.join('/');
    if (kind == 'actions') {
      final values = request.body.isEmpty ? null : jsonDecode(request.body);
      if (name == 'startSession') return say({'ok': true, 'data': session});
      done.add((name: name, values: values));
      if (slow != null) await slow;
      return refuse.containsKey(name) ? say({'ok': false, 'error': refuse[name]}, 400) : say({'ok': true, 'data': gives[name]});
    }
    final query = request.url.query;
    final exact = query.isEmpty ? name : '$name?$query';
    // A list with filters nothing was recorded for answers as without them.
    final found = screens.containsKey(exact) ? screens[exact] : (request.url.queryParameters.containsKey('id') ? null : screens[name]);
    return found == null ? say({'ok': false, 'error': 'This page could not be found.', 'code': 'not_found'}, 404) : say({'ok': true, 'data': found});
  });
}

/// The app with stand-ins, before [HandyApp.start].
Future<HandyApp> standInApp({required AppKind kind, required StandInSite site, StandInBackend? backend, Lang lang = Lang.en, String? look, Widget? Function(String link)? pageFor}) async {
  // This file is for tests, though it isn't in a test folder: both apps use it.
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({'lang': lang.name, if (look != null) 'look': look});
  site.session['language'] = lang.name;
  final signIn = backend ?? StandInBackend(uid: 'person');
  const config = AppConfig(apiUrl: 'http://site.test', projectId: 'test', apiKey: 'test', androidAppId: 'test', iosAppId: 'test', senderId: 'test', storageBucket: 'test');
  late final HandyApp app;
  final api = Api(config: config, token: signIn.token, language: () => app.lang.name, offline: () => app.t('Network error. Check your connection and try again.'), client: site.client);
  return app = HandyApp(kind: kind, config: config, backend: signIn, prefs: await SharedPreferences.getInstance(), api: api)..pageFor = pageFor;
}

/// The real letters, so that what is too wide in a test is too wide on a phone.
Future<void> loadLetters(String core) async {
  for (final (family, file, weights) in const [('Sora', 'Sora', [400, 500, 600, 700, 800]), ('NotoSerifSinhala', 'NotoSerifSinhala', [400, 500, 600, 700]), ('NotoSansTamil', 'NotoSansTamil', [400, 500, 600, 700])]) {
    final loader = FontLoader('packages/handy_core/$family');
    for (final weight in weights) {
      loader.addFont(File('$core/assets/fonts/$file-$weight.ttf').readAsBytes().then((bytes) => ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}
