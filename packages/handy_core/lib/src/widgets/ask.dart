import 'package:flutter/material.dart';

import '../base/api.dart';
import '../base/app.dart';
import '../base/format.dart';
import '../base/theme.dart';
import 'basics.dart';
import 'fields.dart';
import 'media.dart';

/// Does something on the website. What went wrong is said at the bottom of the screen; afterwards every screen reads again.
Future<Answer> perform(BuildContext context, String action, [Object? values, String? done]) async {
  final app = context.appNow;
  final answer = await app.api.act(action, values);
  if (answer.ok) app.changed();
  final message = answer.ok ? done : (answer.fieldErrors.values.firstOrNull ?? answer.error);
  if (message != null && context.mounted) say(context, message);
  return answer;
}

/// A button that does one thing and waits for it.
class ActButton extends StatefulWidget {
  const ActButton(this.label, {super.key, required this.act, this.look = Look.filled, this.icon, this.expand = true, this.small = false, this.enabled = true});
  final String label;
  final Future<void> Function() act;
  final Look look;
  final IconData? icon;
  final bool expand, small, enabled;
  @override
  State<ActButton> createState() => _ActButtonState();
}

class _ActButtonState extends State<ActButton> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => HandyButton(
        widget.label,
        look: widget.look,
        icon: widget.icon,
        expand: widget.expand,
        small: widget.small,
        busy: _busy,
        onPressed: widget.enabled
            ? () async {
                setState(() => _busy = true);
                try {
                  await widget.act();
                } finally {
                  if (mounted) setState(() => _busy = false);
                }
              }
            : null,
      );
}

enum AskKind { text, area, whole, pick, chips, day, slot, rating, files }

/// One question in a sheet.
class Ask {
  const Ask(this.name, this.label, {this.kind = AskKind.text, this.choices = const [], this.initial, this.hint, this.example, this.max, this.daysAhead = 30, this.maxFiles = 5, this.allowed = Allowed.photosAndPdfs, this.folder});
  final String name, label;
  final AskKind kind;
  final List<Choice<String>> choices;
  final Object? initial;
  final String? hint, example;
  final int? max;
  final int daysAhead, maxFiles;
  final Allowed allowed;

  /// For files: where drafts go, given the key of this attempt.
  final String Function(String uid, String key)? folder;
}

/// Asks a few questions in a sheet, then does something with the answers. Returns what came of it, or null if the person closed it.
Future<Answer?> ask(
  BuildContext context, {
  required String title,
  String? intro,
  List<Ask> asks = const [],
  required String action,
  Map<String, Object?> values = const {},
  required String submit,
  Look look = Look.filled,
  String? done,

  /// Adds a key to the answers, for things that must never be sent twice.
  bool keyed = false,

  /// Shapes the answers when the website expects them another way.
  Map<String, Object?> Function(Map<String, Object?> values)? shape,
}) =>
    showModalBottomSheet<Answer>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AskSheet(title: title, intro: intro, asks: asks, action: action, values: values, submit: submit, look: look, done: done, keyed: keyed, shape: shape, page: context),
    );

class _AskSheet extends StatefulWidget {
  const _AskSheet({required this.title, this.intro, required this.asks, required this.action, required this.values, required this.submit, required this.look, this.done, required this.keyed, this.shape, required this.page});
  final String title, action, submit;
  final String? intro, done;
  final List<Ask> asks;
  final Map<String, Object?> values;
  final Look look;
  final bool keyed;
  final Map<String, Object?> Function(Map<String, Object?>)? shape;

  /// Where it was opened from, to say how it went after the sheet closes.
  final BuildContext page;
  @override
  State<_AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<_AskSheet> {
  final _key = newKey();
  late final _texts = {for (final a in widget.asks) if (const {AskKind.text, AskKind.area, AskKind.whole}.contains(a.kind)) a.name: TextEditingController(text: '${a.initial ?? ''}')};
  late final Map<String, Object?> _picked = {for (final a in widget.asks) if (!_texts.containsKey(a.name)) a.name: a.initial};
  late final _files = {
    for (final a in widget.asks)
      if (a.kind == AskKind.files) a.name: Uploads(backend: context.appNow.backend, folder: () => a.folder!(context.appNow.backend.uid!, _key), max: a.maxFiles, allowed: a.allowed),
  };
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _texts.values) {
      c.dispose();
    }
    for (final u in _files.values) {
      u.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    if (_files.values.any((u) => u.busy)) return say(context, context.appNow.t('Wait for your files to finish uploading.'));
    if (_files.values.any((u) => u.failed)) return say(context, context.appNow.t("Some files didn't upload. Try them again or remove them."));
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    final app = context.appNow;
    var values = <String, Object?>{
      ...widget.values,
      if (widget.keyed) 'submissionKey': _key,
      for (final a in widget.asks)
        if (a.kind == AskKind.files)
          a.name: _files[a.name]!.values
        else if (a.kind == AskKind.slot)
          a.name: {'date': _picked['${a.name}.date'] ?? '', 'timeSlot': _picked['${a.name}.timeSlot'] ?? ''}
        else
          a.name: _texts[a.name]?.text ?? _picked[a.name] ?? '',
    };
    values = widget.shape?.call(values) ?? values;
    final answer = await app.api.act(widget.action, values);
    if (!mounted) return;
    if (answer.ok) {
      Navigator.of(context).pop(answer);
      app.changed();
      if (widget.done != null && widget.page.mounted) say(widget.page, widget.done!);
      return;
    }
    final names = widget.asks.map((a) => a.name).toSet();
    setState(() {
      _busy = false;
      _errors = answer.fieldErrors;
      final elsewhere = [for (final e in answer.fieldErrors.entries) if (!names.any((n) => e.key == n || e.key.startsWith('$n.'))) e.value];
      _error = answer.fieldErrors.isEmpty ? answer.error : elsewhere.firstOrNull;
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.title, style: context.text.headlineSmall),
            if (widget.intro != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(widget.intro!, style: context.text.bodyMedium!.copyWith(color: context.c.mutedForeground))),
            const SizedBox(height: 18),
            for (final a in widget.asks) _field(a),
            if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: Note(_error!, tone: Tone.danger)),
            HandyButton(widget.submit, look: widget.look == Look.danger ? Look.urgent : widget.look, busy: _busy, onPressed: _send),
          ]),
        ),
      );

  Widget _field(Ask a) {
    void pick(Object? v) => setState(() => _picked[a.name] = v);
    final error = _errors[a.name];
    return switch (a.kind) {
      AskKind.text => HandyField(label: a.label, controller: _texts[a.name]!, hint: a.hint, example: a.example, max: a.max, error: error),
      AskKind.area => HandyField(label: a.label, controller: _texts[a.name]!, hint: a.hint, example: a.example, max: a.max, error: error, lines: 3),
      AskKind.whole => HandyField(label: a.label, controller: _texts[a.name]!, hint: a.hint, example: a.example, error: error, digits: true),
      AskKind.pick => PickField<String>(label: a.label, choices: a.choices, value: _picked[a.name] as String?, error: error, hint: a.hint, onChanged: pick),
      AskKind.chips => Labelled(label: a.label, error: error, answer: _picked[a.name], hint: a.hint, child: Chips<String>(choices: a.choices, chosen: {if (_picked[a.name] is String) _picked[a.name]! as String}, onTap: pick)),
      AskKind.day => Labelled(label: a.label, error: error, answer: _picked[a.name], hint: a.hint, child: DayStrip(value: _picked[a.name] as String?, onChanged: pick, first: colomboToday(), last: addDays(colomboToday(), a.daysAhead))),
      AskKind.slot => Labelled(
          label: a.label,
          hint: a.hint,
          bottom: 0,
          child: SlotPicker(
            day: _picked['${a.name}.date'] as String?,
            slot: _picked['${a.name}.timeSlot'] as String?,
            daysAhead: a.daysAhead,
            dayError: _errors['${a.name}.date'] ?? error,
            slotError: _errors['${a.name}.timeSlot'],
            onDay: (v) => setState(() => _picked['${a.name}.date'] = v),
            onSlot: (v) => setState(() => _picked['${a.name}.timeSlot'] = v),
          ),
        ),
      AskKind.rating => Labelled(label: a.label, error: error, answer: _picked[a.name], hint: a.hint, child: Align(alignment: Alignment.centerLeft, child: Stars(int.tryParse('${_picked[a.name]}') ?? 0, size: 36, onChanged: (v) => pick('$v')))),
      AskKind.files => Labelled(label: a.label, error: error, hint: a.hint, child: UploadTiles(uploads: _files[a.name]!)),
    };
  }
}
