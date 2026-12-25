import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Which of the two apps this is.
enum AppKind { customer, technician }

/// Where the app connects to, given when it is built: `--dart-define-from-file=config/live.json`.
/// None of these are secrets. Secret keys stay on the website's server.
class AppConfig {
  const AppConfig({
    required this.apiUrl,
    required this.projectId,
    required this.apiKey,
    required this.androidAppId,
    required this.iosAppId,
    required this.senderId,
    required this.storageBucket,
    this.iosClientId = '',
    this.iosBundleId = '',
    this.emulators = '',
    this.googleSignIn = false,
    this.phoneSignIn = false,
  });

  factory AppConfig.fromEnvironment() => const AppConfig(
        apiUrl: String.fromEnvironment('API_URL'),
        projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
        apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
        androidAppId: String.fromEnvironment('FIREBASE_ANDROID_APP_ID'),
        iosAppId: String.fromEnvironment('FIREBASE_IOS_APP_ID'),
        senderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
        storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
        iosClientId: String.fromEnvironment('FIREBASE_IOS_CLIENT_ID'),
        iosBundleId: String.fromEnvironment('IOS_BUNDLE_ID'),
        emulators: String.fromEnvironment('EMULATORS'),
        googleSignIn: bool.fromEnvironment('GOOGLE_SIGN_IN'),
        phoneSignIn: bool.fromEnvironment('PHONE_SIGN_IN'),
      );

  final String apiUrl, projectId, apiKey, androidAppId, iosAppId, senderId, storageBucket, iosClientId, iosBundleId;

  /// "127.0.0.1:21001:21002:21003": the Firebase emulators for sign-in, database and files. Empty: the real project.
  final String emulators;

  /// Shown only once they work: both need the apps registered with Firebase.
  final bool googleSignIn, phoneSignIn;

  String get appId => !kIsWeb && Platform.isIOS ? iosAppId : androidAppId;

  /// What is missing before the app can start, or null.
  String? get missing {
    final needed = {'API_URL': apiUrl, 'FIREBASE_PROJECT_ID': projectId, 'FIREBASE_API_KEY': apiKey, 'the Firebase app ID': appId, 'FIREBASE_SENDER_ID': senderId, 'FIREBASE_STORAGE_BUCKET': storageBucket};
    final empty = [for (final e in needed.entries) if (e.value.isEmpty) e.key];
    return empty.isEmpty ? null : empty.join(', ');
  }

  /// This computer, seen from where the app runs: the Android emulator calls it 10.0.2.2.
  String reachable(String host) => !kIsWeb && Platform.isAndroid ? host.replaceAll(RegExp(r'127\.0\.0\.1|localhost'), '10.0.2.2') : host;

  Uri site(String path) => Uri.parse('${reachable(apiUrl).replaceAll(RegExp(r'/+$'), '')}$path');
}
