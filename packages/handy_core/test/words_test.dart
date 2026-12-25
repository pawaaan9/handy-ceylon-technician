import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:handy_core/handy_core.dart';

/// Every text either app shows needs a Sinhala and a Tamil version. Finds the texts in the source, of this package and of the app it is in.
void main() {
  Map<String, dynamic> read(String file) => (jsonDecode(File(file).readAsStringSync()) as Map).cast<String, dynamic>();
  Map<String, String> words(Object? of) => (of! as Map).cast<String, String>();
  final web = {for (final lang in const ['si', 'ta']) lang: words(read('assets/i18n/$lang.json'))};
  Map<String, String> inFolder(String root) => {
        for (final file in Directory(root).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
          for (final text in textsIn(file.readAsStringSync())) text: file.path,
      };

  final shared = {
    for (final labels in allLabels)
      for (final label in labels.values) label: 'labels.dart',
    for (final d in districts) d: 'labels.dart',
    ...inFolder('lib'),
  };
  // Beside the app this package is in, or on its own.
  final app = Directory('../../lib').existsSync() ? inFolder('../../lib') : const <String, String>{};
  final sharedWords = read('assets/i18n/apps.json');
  final appWords = app.isEmpty ? const {'si': <String, String>{}, 'ta': <String, String>{}} : read('../../assets/i18n/app.json');

  for (final lang in const ['si', 'ta']) {
    void check(String name, Map<String, String> texts, List<Map<String, String>> known) => test('$name: every text has a translation in $lang', () {
          final missing = [for (final e in texts.entries) if (!known.any((k) => k.containsKey(e.key))) '${jsonEncode(e.key)}  (${e.value})'];
          if (missing.isNotEmpty) fail('No translation:\n${missing.join('\n')}');
        });
    check('shared', shared, [web[lang]!, words(sharedWords[lang])]);
    check('app', app, [web[lang]!, words(sharedWords[lang]), words(appWords[lang])]);

    test('translations in $lang keep their placeholders', () {
      final holes = RegExp(r'\{\w+\}');
      String of(String s) => (holes.allMatches(s).map((m) => m[0]!).toList()..sort()).join();
      expect([for (final e in {...words(sharedWords[lang]), ...words(appWords[lang])}.entries) if (of(e.key) != of(e.value)) e.key], isEmpty);
    });
  }

  test('no translation is left over', () {
    expect([for (final key in words(sharedWords['si']).keys) if (!shared.containsKey(key) || web['si']!.containsKey(key)) key], isEmpty);
    expect([for (final key in words(appWords['si']).keys) if (!app.containsKey(key) || web['si']!.containsKey(key) || shared.containsKey(key)) key], isEmpty);
    for (final own in [sharedWords, appWords]) {
      expect(words(own['ta']).keys.toSet(), words(own['si']).keys.toSet());
    }
  });
}

/// Not texts to translate: names, and pieces of code that look like words.
final _names = {
  'Handy Ceylon', 'PayHere', 'POST', 'GET', 'Sora', 'NotoSerifSinhala', 'NotoSansTamil', 'Noto Serif Sinhala', 'Noto Sans Tamil', 'Authorization', 'Bearer', 'Content-Type', 'Accept-Language',
  'API_URL', 'FIREBASE_PROJECT_ID', 'FIREBASE_API_KEY', 'FIREBASE_ANDROID_APP_ID', 'FIREBASE_IOS_APP_ID', 'FIREBASE_SENDER_ID', 'FIREBASE_STORAGE_BUCKET', 'FIREBASE_IOS_CLIENT_ID', 'IOS_BUNDLE_ID', 'EMULATORS', 'GOOGLE_SIGN_IN',
  'PHONE_SIGN_IN', 'KB', 'MB', 'LKR', '+94', 'application/json; charset=utf-8', ...englishMonths,
};

/// The texts in one file: what is given to t, tn and t.n, and any other literal that reads like a sentence or a label.
Set<String> textsIn(String code) {
  final found = <String>{};
  final calls = <({String name, int argument, bool inside})>[];
  var i = 0;
  var before = ''; // the code just before the current place, without spaces
  void note(String c) => before = '$before$c'.replaceAll(RegExp(r'\s+$'), '').split('').reversed.take(24).toList().reversed.join();

  void scan(bool Function() end) {
    while (i < code.length && !end()) {
      final c = code[i];
      if (code.startsWith('//', i)) {
        i = code.indexOf('\n', i);
        if (i < 0) i = code.length;
        continue;
      }
      if (code.startsWith('import ', i) || code.startsWith('export ', i)) {
        if (i == 0 || code[i - 1] == '\n') {
          i = code.indexOf(';', i) + 1;
          continue;
        }
      }
      if (c == "'" || c == '"') {
        final raw = i > 0 && code[i - 1] == 'r' && (i < 2 || !RegExp(r'\w').hasMatch(code[i - 2]));
        final lead = before;
        final quote = code.startsWith(c * 3, i) ? c * 3 : c;
        i += quote.length;
        final text = StringBuffer();
        var mixed = false;
        while (!code.startsWith(quote, i)) {
          if (!raw && code[i] == r'\') {
            text.write(switch (code[i + 1]) { 'n' => '\n', final other => other });
            i += 2;
          } else if (!raw && code.startsWith(r'${', i)) {
            mixed = true;
            i += 2;
            var depth = 0;
            scan(() {
              if (code[i] == '{') depth++;
              if (code[i] == '}') return depth-- == 0;
              return false;
            });
            i++;
          } else {
            if (!raw && code[i] == r'$') mixed = true;
            text.write(code[i++]);
          }
        }
        i += quote.length;
        final value = text.toString();
        final after = code.substring(i).trimLeft();
        final compared = lead.endsWith('==') || lead.endsWith('!=') || after.startsWith('=>') || lead.endsWith('[') || (after.startsWith(':') && (lead.endsWith('{') || lead.endsWith(','))) || after.startsWith('||') || lead.endsWith('case');
        final call = calls.lastOrNull;
        final given = call != null && ((call.name == 't' && call.argument == 0) || ((call.name == 'tn' || call.name == 'n') && (call.argument == 1 || call.argument == 2)));
        final reads = RegExp(r"^ ?[A-Z“+][\w'’]*([ ,.!?…-].*[a-z].*)?$", dotAll: true).hasMatch(value) || (value.contains(' ') && RegExp(r'^[a-z]').hasMatch(value) && lead.endsWith(':'));
        final code_ = RegExp(r'^[A-Z][A-Z0-9_]*$').hasMatch(value) || RegExp(r'^[a-z]+([A-Z]\w*)?$').hasMatch(value) && !given;
        if (!mixed && !raw && !compared && !code_ && value.trim().length > 1 && !_names.contains(value) && (given || reads)) found.add(value);
        note("'");
        continue;
      }
      if (c == '(' || c == '[' || c == '{') {
        final match = RegExp(r'(\w+)$').firstMatch(before);
        final name = c == '(' && match != null ? match[1]! : '';
        final last = calls.lastOrNull;
        // A choice inside a call's text is still that text: t(a ? 'x' : 'y'), t(switch (a) { … }).
        final inside = last != null && ((c == '(' && name.isEmpty) || (c == '{' && before.endsWith(')') && last.name != ''));
        calls.add(inside ? (name: last.name, argument: last.argument, inside: true) : (name: name, argument: 0, inside: false));
      } else if ((c == ')' || c == ']' || c == '}') && calls.isNotEmpty) {
        calls.removeLast();
      } else if (c == ',' && calls.isNotEmpty && !calls.last.inside) {
        final last = calls.removeLast();
        calls.add((name: last.name, argument: last.argument + 1, inside: false));
      }
      note(c);
      i++;
    }
  }

  scan(() => false);
  return found;
}
