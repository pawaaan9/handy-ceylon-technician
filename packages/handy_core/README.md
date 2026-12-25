# handy_core

What the customer app and the technician app share: colours, letters and widgets, the three languages, signing in, chat, the parts of a
job both show, and talking to the website.

**Both apps carry the same copy.** Change it in one app, then run `sh tool/share_core.sh <the other app's folder>` there.

- `lib/handy_core.dart`: everything the apps use.
- `lib/testing.dart`: stand-ins for Firebase and the website, for tests only.
- `assets/i18n`: the website's dictionaries, word for word. English is the text in the code.
- `assets/fonts`: Sora, Noto Serif Sinhala and Noto Sans Tamil, as on the website, under the SIL Open Font License.
