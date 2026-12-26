# handy_core

What the customer app and the technician app share: colours, letters and widgets, the three languages, signing in, chat, the parts of a
job both show, and talking to the website.

**Both apps carry the same copy.** Change it in one app, then run `sh tool/share_core.sh <the other app's folder>` there.

- `lib/handy_core.dart`: everything the apps use.
- `lib/testing.dart`: stand-ins for Firebase and the website, for tests only.
- `lib/src/base/outbox.dart`: messages on their way. They show at once, keep their order, and are tried again without a connection.
- `lib/src/widgets/tabs.dart`: the bar at the bottom, with a small house on the open tab.
- `lib/src/widgets/logo.dart`: the shield, with "technician." below it in the technician app. The icons and start screens in both apps' `android`
  and `ios` folders show the same logo: change them together.
- `assets/i18n`: the website's dictionaries, word for word. English is the text in the code.
- `assets/fonts`: Sora, Noto Serif Sinhala and Noto Sans Tamil, as on the website, under the SIL Open Font License.
