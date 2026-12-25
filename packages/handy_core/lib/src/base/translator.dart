import 'dart:convert';

import 'package:flutter/services.dart';

import 'format.dart';

/// The app's languages, each named in its own script so anyone can find theirs.
enum Lang {
  en('English'),
  si('සිංහල'),
  ta('தமிழ்');

  const Lang(this.label);
  final String label;
  static Lang? of(String? code) => Lang.values.asNameMap()[code];
}

/// The English sentence is the key, as on the website, and most translations are the website's own
/// (assets/i18n/si.json and ta.json). What both apps say is in apps.json, and each app has its own assets/i18n/app.json.
/// `{name}` marks what is filled in, and a word with two meanings carries a note that never shows: "Free#time".
class Translator {
  Translator(this.lang, this.messages);

  final Lang lang;
  final Map<String, String> messages;

  static final english = Translator(Lang.en, const {});

  static Future<Translator> load(Lang lang, {AssetBundle? from}) async {
    if (lang == Lang.en) return english;
    final bundle = from ?? rootBundle;
    const folder = 'packages/handy_core/assets/i18n';
    Future<Map<String, dynamic>> read(String file) async => (jsonDecode(await bundle.loadString(file)) as Map).cast<String, dynamic>();
    final site = await read('$folder/${lang.name}.json');
    final own = [for (final file in const ['$folder/apps.json', 'assets/i18n/app.json']) (await read(file))[lang.name] as Map];
    return Translator(lang, {...site.cast<String, String>(), for (final words in own) ...words.cast<String, String>()});
  }

  String _look(String text) => messages[text] ?? text.replaceFirst(RegExp(r'#[a-z]+$'), '');

  static String _fill(String text, Map<String, Object>? values) => values == null
      ? text
      : text.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => values.containsKey(m[1]) ? '${values[m[1]]}' : m[0]!);

  String call(String text, [Map<String, Object>? values]) => _fill(_look(text), values);

  /// One thing or several: `t.n(jobs, '{n} job', '{n} jobs')`.
  String n(int count, String one, String many, [Map<String, Object>? values]) => _fill(_look(count == 1 ? one : many), {'n': count, ...?values});

  // ── Finished sentences ──────────────────────────────────────────────────

  late final List<({RegExp test, int count, String translation, int fixed})> _patterns = [
    for (final e in messages.entries)
      if (e.key.contains('{1}'))
        (
          test: RegExp('^${e.key.split(RegExp(r'\{\d+\}')).map(RegExp.escape).join(r'([\s\S]+?)')}\$'),
          count: RegExp(r'\{\d+\}').allMatches(e.key).length,
          translation: e.value,
          fixed: e.key.replaceAll(RegExp(r'\{\d+\}'), '').length,
        ),
  ]..sort((a, b) => b.fixed - a.fixed);

  static final _seams = RegExp(r'''(: | — | · |, (?=[A-Z][a-z]+ \()|(?<=[.!?”"]) )''');

  /// A finished English sentence from the database, whose details are already filled in, such as a new notification.
  /// The website's own answers arrive translated.
  String message(String text) => lang == Lang.en || text.isEmpty ? text : _dates(_whole(text, 0));

  String? _finished(String text, int depth) {
    if (messages.containsKey(text)) return messages[text];
    final label = text[0].toUpperCase() + text.substring(1);
    if (depth > 0 && messages.containsKey(label)) return messages[label];
    if (text.endsWith('.') && messages.containsKey(text.substring(0, text.length - 1))) return '${messages[text.substring(0, text.length - 1)]}.';
    for (final p in _patterns) {
      final found = p.test.firstMatch(text);
      if (found != null) return _fill(p.translation, {for (var i = 1; i <= p.count; i++) '$i': _whole(found[i]!, depth + 1)});
    }
    return null;
  }

  String _whole(String text, int depth) {
    final core = text.trim();
    if (core.isEmpty || depth > 3) return text;
    var translated = _finished(core, depth);
    if (translated == null) {
      // Several sentences in a row, some of them a person's own words: those stay as they are.
      final out = StringBuffer();
      var at = 0;
      for (final seam in _seams.allMatches(core)) {
        final part = core.substring(at, seam.start);
        out.write(part.isEmpty ? part : _finished(part, depth) ?? part);
        out.write(seam[0]);
        at = seam.end;
      }
      final last = core.substring(at);
      out.write(at == 0 || last.isEmpty ? last : _finished(last, depth) ?? last);
      translated = out.toString();
    }
    final start = text.indexOf(core);
    return text.substring(0, start) + translated + text.substring(start + core.length);
  }

  static final _writtenDate = RegExp('\\b(${englishMonths.join('|')}) (\\d{1,2}), (\\d{4})(?:, (\\d{1,2}):(\\d{2})\\s([AP]M))?');

  /// "Dec 24, 2026" inside a finished sentence, the way this language writes it.
  String _dates(String text) => text.replaceAllMapped(_writtenDate, (m) {
        final day = '${m[3]}-${two(englishMonths.indexOf(m[1]!) + 1)}-${two(int.parse(m[2]!))}';
        if (m[4] == null) return formatDay(day, lang);
        final hour = int.parse(m[4]!) % 12 + (m[6] == 'PM' ? 12 : 0);
        return '${formatDay(day, lang)}, ${formatClock(hour, int.parse(m[5]!), lang)}';
      });
}
