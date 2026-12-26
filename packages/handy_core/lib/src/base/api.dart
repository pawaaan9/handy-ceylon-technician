import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'json.dart';

/// What came of asking the website for something. [error] is already in the person's language.
class Answer {
  const Answer.ok(this.data) : ok = true, error = null, code = null, fieldErrors = const {};
  const Answer.failed(this.error, {this.code, this.fieldErrors = const {}}) : ok = false, data = null;

  final bool ok;
  final dynamic data;
  final String? error;

  /// "offline", "signed_out", "wrong_role", "not_found"… or null when the request itself was refused.
  final String? code;

  /// What to correct, by the name of the field.
  final Map<String, String> fieldErrors;

  Json get json => data is Map ? (data as Map).cast<String, dynamic>() : const {};
}

/// The website's connection for the apps: every rule about prices, approvals and payments is applied there.
class Api {
  Api({required this.config, required this.token, required this.language, required this.offline, http.Client? client}) : _http = client ?? http.Client();

  final AppConfig config;
  final Future<String?> Function({bool fresh}) token;
  final String Function() language;

  /// "Check your connection", in the app's language.
  final String Function() offline;

  /// Told when the website no longer accepts this sign-in.
  void Function(String message)? onSignedOut;

  final http.Client _http;
  static const _patience = Duration(seconds: 30);

  Future<Map<String, String>> headers({bool fresh = false}) async {
    final idToken = await token(fresh: fresh);
    return {'Accept-Language': language(), if (idToken != null) 'Authorization': 'Bearer $idToken'};
  }

  /// Things the app does by itself, and those that bring the person no news.
  static const _quiet = {'startSession', 'setLanguage', 'markNotificationsRead', 'markConversationRead', 'sendMessage'};
  int _acting = 0;
  DateTime? _acted;

  /// The person has just done something here, so its confirmation is no news to them.
  bool get justActed => _acting > 0 || (_acted != null && DateTime.now().difference(_acted!).inSeconds < 3);

  /// Does something: one of the website's own actions.
  Future<Answer> act(String name, [Object? values]) async {
    final person = !_quiet.contains(name);
    if (person) _acting++;
    try {
      return await _ask((headers) => _http.post(
            config.site('/api/apps/v1/actions/$name'),
            headers: {...headers, 'Content-Type': 'application/json; charset=utf-8'},
            body: values == null ? '' : jsonEncode(values),
          ));
    } finally {
      if (person) {
        _acting--;
        _acted = DateTime.now();
      }
    }
  }

  /// Reads what a screen shows.
  Future<Answer> see(String screen, [Map<String, Object?> params = const {}]) {
    final query = <String, List<String>>{
      for (final e in params.entries)
        if (e.value is Iterable) e.key: [for (final v in e.value as Iterable) '$v'] else if (e.value != null && '${e.value}'.isNotEmpty) e.key: ['${e.value}'],
    };
    final url = config.site('/api/apps/v1/screens/$screen').replace(queryParameters: query.isEmpty ? null : query);
    return _ask((headers) => _http.get(url, headers: headers));
  }

  Future<Answer> _ask(Future<http.Response> Function(Map<String, String> headers) send) async {
    try {
      final signedIn = await headers();
      var answer = _read(await send(signedIn).timeout(_patience));
      if (answer.code == 'signed_out' && signedIn.containsKey('Authorization')) {
        // The token may only have run out, or been given before a change to the account.
        answer = _read(await send(await headers(fresh: true)).timeout(_patience));
        if (answer.code == 'signed_out') onSignedOut?.call(answer.error ?? '');
      }
      return answer;
    } on Exception {
      return Answer.failed(offline(), code: 'offline');
    }
  }

  Answer _read(http.Response response) {
    final Object? body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body is! Map) throw const FormatException('not an answer');
    if (body['ok'] == true) return Answer.ok(body['data']);
    final fields = body['fieldErrors'];
    return Answer.failed('${body['error'] ?? ''}', code: body['code'] as String?, fieldErrors: fields is Map ? {for (final e in fields.entries) '${e.key}': '${e.value}'} : const {});
  }

  /// Files in messages and support cases open at addresses on the website that check who is asking.
  Uri file(String href) => config.site(href);

  Future<void> download(String href, File into) async {
    final response = await _http.get(file(href), headers: await headers()).timeout(const Duration(minutes: 2));
    if (response.statusCode != 200) throw HttpException('status ${response.statusCode}');
    await into.writeAsBytes(response.bodyBytes);
  }
}
