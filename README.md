# Handy Ceylon Technician

The app for technicians: apply, take jobs, send quotations, do the work and see what was earned.

- **Join:** apply with documents and photos, and follow the decision. An administrator approves on the website; nobody can approve themselves.
- **Take jobs:** go online for urgent work, offer a visit, or send an itemized quotation from the customer's photos.
- **Work:** each step of the job, quotations and price changes, moving a visit, finishing with before and after photos.
- **Get paid:** report cash, see each payment with Handy Ceylon's commission and your share.
- **Run your week:** calendar, working hours, days off, service area, reviews, notifications and chat.

English, Sinhala and Tamil; light and dark; phones and tablets; Android and iPhone.

The [website](https://github.com/pawaaan9/handy-ceylon) is this app's server: the same accounts, jobs and messages, and one set of rules for
prices, commission, approvals and payments. The customer app is in its own repository. Administrators use the website.

## Running it on this computer

Needs Flutter 3.38 and, for iPhones, Xcode with CocoaPods. Nothing here touches the real project.

1. In the website's folder, start the Firebase emulators with `npm run emulators`, then the website set up for them (its README, "Local emulators").
2. In this folder:

```sh
flutter pub get
flutter run --dart-define-from-file=config/dev.json
```

The same settings work on an iPhone simulator and an Android emulator.

## Using the real project

Copy `config/live.example.json` to `config/live.json` (git-ignored) and fill it in, then use
`--dart-define-from-file=config/live.json`.

| Name | Where it comes from |
|---|---|
| `API_URL` | The website's public address, with `https://` |
| `FIREBASE_…` | Firebase console > Project settings > Your apps, after adding an Android app `com.handyceylon.technician` and an iOS app `com.handyceylon.technician` |
| `IOS_BUNDLE_ID` | `com.handyceylon.technician` |
| `GOOGLE_SIGN_IN`, `PHONE_SIGN_IN` | `true` once that way of signing in is set up for these apps in Firebase; the buttons stay hidden until then |

- **Google on Android:** add the SHA-1 and SHA-256 of the signing key to the Android app in Firebase.
- **Google on iPhone:** `FIREBASE_IOS_CLIENT_ID`, and its reversed form as a URL scheme in `ios/Runner/Info.plist`.
- The website must be online, with the index for conversations deployed (`firebase deploy --only firestore:indexes` there).

These values aren't secrets: every copy of the app carries them, and Firebase's rules and the website protect the data. Secret keys, such as
PayHere's or a service account's, never belong here.

## Where things are

| Folder | What is in it |
|---|---|
| `lib/src` | This app's own screens |
| `packages/handy_core` | What both apps share: colours and letters, translations, signing in, chat, talking to the website |
| `assets/i18n/app.json` | Sinhala and Tamil for words only this app uses |
| `config` | Which website and Firebase project to use |

**Both apps carry the same copy of `packages/handy_core`.** After changing it, copy it to the other app and commit both:

```sh
sh tool/share_core.sh ../handy-ceylon-customer
```

Text is written in English in the code, as `t('…')`. The words come from the website's dictionaries: after changing those, copy
`src/i18n/messages/si.json` and `ta.json` to `packages/handy_core/assets/i18n/`. The tests name any text without a translation.

## Checks

```sh
dart analyze lib test packages
flutter test
(cd packages/handy_core && flutter test)
```

`test/pages_test.dart` opens every page with answers recorded from the website (`test/answers.json`, test people only) on a small phone,
a phone with large letters, a tablet and a phone on its side, in all three languages, and fails when something doesn't fit.

## Releasing

1. **Android:** make an upload key (`keytool -genkey -v -keystore upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`), keep it outside
   Git with a backup, and write `android/key.properties` (git-ignored) with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. Then
   `flutter build appbundle --dart-define-from-file=config/live.json`. Without that file the build is signed with a test key, which Google Play refuses.
2. **iPhone:** choose the team in Xcode (`ios/Runner.xcworkspace`), then `flutter build ipa --dart-define-from-file=config/live.json`.
3. Raise `version` in `pubspec.yaml` each time.

## Not in the app yet

- **Notifications while the app is closed.** The app shows them while it is open. Pushing them needs the apps added to Firebase, and an Apple Developer account for iPhones.
- **Google and phone sign-in** stay hidden until they are set up as above. Email and password work without that.
