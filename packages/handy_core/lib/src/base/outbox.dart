import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';
import 'json.dart';

/// Where a message written on this phone has got to.
enum Way {
  /// Waiting its turn, or on its way right now.
  going,

  /// It didn't go. [Outgoing.problem] says why.
  stuck,

  /// The website has it. It stays here until it is seen in the conversation.
  accepted,
}

class Outgoing {
  Outgoing({required this.chat, required this.id, required this.key, required this.body, required this.files});
  final String chat;

  /// What the website will call this message, so the two are known to be the same one.
  final String id;

  /// Names this message in every attempt, so it is never posted twice.
  final String key;
  final String body;
  final List<({File file, Json sent})> files;
  final DateTime at = DateTime.now();

  Way way = Way.going;
  String? problem;
  bool _noConnection = false;

  /// The website said no, so only a change could help.
  bool get refused => way == Way.stuck && !_noConnection;
}

/// Messages on their way. A message is on screen as soon as it is written, those of one conversation go one after the other,
/// and they keep going when the conversation is closed. Without a connection they are tried again by themselves.
/// Kept in memory only: people's messages aren't left on the phone.
class Outbox extends ChangeNotifier {
  Outbox({required Future<Answer> Function(String name, Object? values) act, required String? Function() uid}) : _act = act, _uid = uid;
  final Future<Answer> Function(String name, Object? values) _act;
  final String? Function() _uid;

  final List<Outgoing> _all = [];
  final Set<String> _busy = {};
  Timer? _next;
  int _misses = 0;

  /// What was being written in each conversation when it was closed.
  final Map<String, String> drafts = {};

  /// Told when the website has taken a message.
  void Function(Outgoing message)? onAccepted;

  /// Oldest first.
  List<Outgoing> of(String chat) => [for (final m in _all) if (m.chat == chat) m];

  /// The website's own rule for naming a message (src/lib/keyed-id.ts).
  static String idOf({required String chat, required String uid, required String key}) => base64Url.encode(sha256.convert(utf8.encode('$chat:$uid:$key')).bytes).substring(0, 24);

  void send({required String chat, required String key, required String body, List<({File file, Json sent})> files = const []}) {
    // Those still here from before go first.
    _free(chat, all: false);
    _all.add(Outgoing(chat: chat, id: idOf(chat: chat, uid: _uid() ?? '', key: key), key: key, body: body, files: files));
    notifyListeners();
    unawaited(_go(chat));
  }

  /// Tries again what is stuck in one conversation.
  void retry(String chat) {
    _free(chat, all: true);
    notifyListeners();
    unawaited(_go(chat));
  }

  /// There may be a connection again.
  void wake() {
    for (final chat in {for (final m in _all) if (m.way == Way.stuck && m._noConnection) m.chat}) {
      _free(chat, all: false);
      unawaited(_go(chat));
    }
    notifyListeners();
  }

  void remove(Outgoing message) {
    if (_all.remove(message)) notifyListeners();
  }

  /// These are in the conversation now.
  void arrived(String chat, bool Function(String id) known) {
    final before = _all.length;
    _all.removeWhere((m) => m.chat == chat && known(m.id));
    if (_all.length != before) notifyListeners();
  }

  /// Someone else may use the phone next.
  void clear() {
    _next?.cancel();
    _all.clear();
    drafts.clear();
    _misses = 0;
    notifyListeners();
  }

  void _free(String chat, {required bool all}) {
    for (final m in _all) {
      if (m.chat != chat || m.way != Way.stuck || !(all || m._noConnection)) continue;
      m
        ..way = Way.going
        ..problem = null;
    }
  }

  Future<void> _go(String chat) async {
    if (!_busy.add(chat)) return;
    try {
      while (true) {
        final m = _all.where((m) => m.chat == chat && m.way == Way.going).firstOrNull;
        if (m == null) return;
        final answer = await _act('sendMessage', {'conversationId': chat, 'clientKey': m.key, 'body': m.body, 'attachments': [for (final f in m.files) f.sent]});
        if (!_all.contains(m)) continue; // seen in the conversation already, or signed out
        if (answer.ok) {
          m.way = Way.accepted;
          _misses = 0;
          onAccepted?.call(m);
        } else {
          // The ones behind it wait as well, so nothing arrives in the wrong order.
          for (final waiting in _all) {
            if (waiting.chat != chat || waiting.way != Way.going) continue;
            waiting
              ..way = Way.stuck
              ..problem = answer.fieldErrors.values.firstOrNull ?? answer.error ?? ''
              .._noConnection = answer.code == 'offline';
          }
          if (answer.code == 'offline') _later();
        }
        notifyListeners();
      }
    } finally {
      _busy.remove(chat);
    }
  }

  void _later() {
    _next?.cancel();
    _next = Timer(Duration(seconds: const [3, 8, 20, 45][math.min(_misses++, 3)]), wake);
  }

  bool _closed = false;
  @override
  void notifyListeners() => _closed ? null : super.notifyListeners();

  @override
  void dispose() {
    _closed = true;
    _next?.cancel();
    super.dispose();
  }
}
