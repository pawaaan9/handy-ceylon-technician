import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import 'config.dart';
import 'json.dart';

/// An unread notification, as it arrives.
class Notice {
  const Notice({required this.id, required this.type, required this.title, required this.body, required this.link, required this.entityId, required this.at, this.count = 1});
  final String id, type, title, body;
  final String? link, entityId;
  final DateTime at;

  /// How many things it stands for: one notification for all the unread messages of a conversation.
  final int count;
}

/// Why signing in failed, in English: the key of its translation.
class SignInProblem implements Exception {
  const SignInProblem(this.message, {this.cancelled = false});
  final String message;
  final bool cancelled;
}

typedef Upload = ({Future<void> done, Stream<double> progress, Future<void> Function() cancel});

/// What the apps use Firebase for: signing in, sending files, and hearing about news as it happens.
/// Everything else goes through the website ([Api]).
abstract class Backend {
  String? get uid;
  String? get email;
  Future<String?> token({bool fresh = false});

  Future<void> signIn(String email, String password);
  Future<void> signInWithGoogle();

  /// Sends an SMS code. The answer checks what the person typed. Null when the phone read the SMS by itself.
  Future<Future<void> Function(String code)?> sendCode(String e164);
  Future<void> linkEmail(String email, String password);
  Future<void> signOut();

  Upload upload(String path, File file, String contentType);

  /// The person's unread notifications. Security Rules allow nobody else's.
  Stream<List<Notice>> notices(String uid);

  /// A conversation's latest messages, newest first.
  Stream<List<Json>> messages(String conversationId, {int limit = 50});
}

class FirebaseBackend implements Backend {
  FirebaseBackend._(this._auth, this._db, this._storage);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  static Future<FirebaseBackend> start(AppConfig config) async {
    final app = await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: config.apiKey,
        appId: config.appId,
        messagingSenderId: config.senderId,
        projectId: config.projectId,
        storageBucket: config.storageBucket,
        authDomain: '${config.projectId}.firebaseapp.com',
        iosClientId: config.iosClientId.isEmpty ? null : config.iosClientId,
        iosBundleId: config.iosBundleId.isEmpty ? null : config.iosBundleId,
      ),
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    final db = FirebaseFirestore.instanceFor(app: app);
    final storage = FirebaseStorage.instanceFor(app: app);
    // People's messages aren't left on the phone.
    db.settings = const Settings(persistenceEnabled: false);
    if (config.emulators.isNotEmpty) {
      final [host, authPort, dbPort, storagePort] = config.emulators.split(':');
      final at = config.reachable(host);
      await auth.useAuthEmulator(at, int.parse(authPort), automaticHostMapping: false);
      db.useFirestoreEmulator(at, int.parse(dbPort), automaticHostMapping: false);
      await storage.useStorageEmulator(at, int.parse(storagePort), automaticHostMapping: false);
    }
    return FirebaseBackend._(auth, db, storage);
  }

  @override
  String? get uid => _auth.currentUser?.uid;
  @override
  String? get email => _auth.currentUser?.email;

  @override
  Future<String?> token({bool fresh = false}) async {
    try {
      return await _auth.currentUser?.getIdToken(fresh);
    } on FirebaseAuthException catch (e) {
      // Without a connection this is worth another try; otherwise the sign-in has ended.
      if (e.code == 'network-request-failed') rethrow;
      return null;
    }
  }

  @override
  Future<void> signIn(String email, String password) => _try(() => _auth.signInWithEmailAndPassword(email: email.trim(), password: password));

  @override
  Future<void> signInWithGoogle() => _try(() => _auth.signInWithProvider(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'})));

  @override
  Future<Future<void> Function(String code)?> sendCode(String e164) async {
    final sent = Completer<Future<void> Function(String code)?>();
    void fail(FirebaseAuthException e) {
      if (!sent.isCompleted) sent.completeError(_problem(e));
    }

    await _auth.verifyPhoneNumber(
      phoneNumber: e164,
      verificationCompleted: (credential) async {
        try {
          await _auth.signInWithCredential(credential);
          if (!sent.isCompleted) sent.complete(null);
        } on FirebaseAuthException catch (e) {
          fail(e);
        }
      },
      verificationFailed: fail,
      codeSent: (id, _) {
        if (sent.isCompleted) return;
        sent.complete((code) => _try(() => _auth.signInWithCredential(PhoneAuthProvider.credential(verificationId: id, smsCode: code.trim()))));
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return sent.future;
  }

  @override
  Future<void> linkEmail(String email, String password) =>
      _try(() => _auth.currentUser!.linkWithCredential(EmailAuthProvider.credential(email: email.trim(), password: password)));

  @override
  Future<void> signOut() => _auth.signOut();

  Future<void> _try(Future<Object?> Function() work) async {
    try {
      await work();
    } on FirebaseAuthException catch (e) {
      throw _problem(e);
    }
  }

  @override
  Upload upload(String path, File file, String contentType) {
    final task = _storage.ref(path).putFile(file, SettableMetadata(contentType: contentType));
    return (
      done: task.then((_) {}),
      progress: task.snapshotEvents.map((s) => s.totalBytes == 0 ? 0.0 : s.bytesTransferred / s.totalBytes).handleError((_) {}),
      cancel: () async => task.cancel(),
    );
  }

  static DateTime _time(Object? value) => value is Timestamp ? value.toDate() : DateTime.now();

  @override
  Stream<List<Notice>> notices(String uid) => _db
      .collection('notifications/$uid/items')
      .where('read', isEqualTo: false)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .where((s) => !s.metadata.isFromCache)
      .map((s) => [
            for (final d in s.docs)
              Notice(
                id: d.id,
                type: '${d.data()['type']}',
                title: '${d.data()['title'] ?? ''}',
                body: '${d.data()['body'] ?? ''}',
                link: d.data()['link'] as String?,
                entityId: d.data()['entityId'] as String?,
                at: _time(d.data()['createdAt']),
                count: (d.data()['count'] as num?)?.toInt() ?? 1,
              ),
          ]);

  @override
  Stream<List<Json>> messages(String conversationId, {int limit = 50}) => _db
      .collection('conversations/$conversationId/messages')
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .where((s) => !s.metadata.isFromCache)
      .map((s) => [
            for (final d in s.docs)
              {
                'id': d.id,
                'mine': d.data()['senderId'] == uid,
                'body': d.data()['body'] ?? '',
                'at': _time(d.data()['createdAt']).toUtc().toIso8601String(),
                'attachments': [
                  for (final (i, a) in ((d.data()['attachments'] as List?) ?? const []).indexed)
                    {'name': a['name'], 'contentType': a['contentType'], 'sizeBytes': a['sizeBytes'], 'href': '/api/messages/$conversationId/${d.id}/$i'},
                ],
              },
          ]);
}

/// The website's words for each problem (features/auth/client/errors.ts). None tells whether an account exists.
SignInProblem _problem(FirebaseAuthException e) {
  if (kDebugMode) debugPrint('[sign-in] ${e.code} ${e.message}');
  return switch (e.code) {
    'invalid-credential' || 'wrong-password' || 'user-not-found' || 'INVALID_LOGIN_CREDENTIALS' => const SignInProblem('Incorrect email or password.'),
    'invalid-email' => const SignInProblem('Enter a valid email address.'),
    'user-disabled' => const SignInProblem('This account has been disabled. Please contact support.'),
    'too-many-requests' => const SignInProblem('Too many attempts. Please wait a few minutes and try again, or reset your password.'),
    'network-request-failed' => const SignInProblem('Network error. Check your connection and try again.'),
    'web-context-canceled' || 'web-context-cancelled' || 'canceled' || 'user-cancelled' => const SignInProblem('', cancelled: true),
    'account-exists-with-different-credential' =>
      const SignInProblem('This email is already registered with a password. Log in with your email and password instead.'),
    'credential-already-in-use' || 'email-already-in-use' => const SignInProblem('This email is already linked to another account.'),
    'provider-already-linked' => const SignInProblem('An email is already linked to this account.'),
    'requires-recent-login' => const SignInProblem('Please log in again to continue.'),
    'weak-password' => const SignInProblem('Choose a stronger password.'),
    'invalid-phone-number' => const SignInProblem('Enter a valid Sri Lankan mobile number.'),
    'missing-phone-number' => const SignInProblem('Enter your mobile number.'),
    'invalid-verification-code' => const SignInProblem('That code is incorrect. Check the SMS and try again.'),
    'session-expired' || 'code-expired' => const SignInProblem('That code has expired. Request a new one.'),
    'quota-exceeded' => const SignInProblem("We can't send more codes right now. Please try again later."),
    _ => const SignInProblem('Something went wrong. Please try again.'),
  };
}
