import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

typedef ErrorOf = String? Function(String field);

/// A form with a page of its own: what's wrong shows by each field, and saving closes it.
class FormScreen extends StatefulWidget {
  const FormScreen({super.key, required this.title, this.intro, required this.action, required this.values, required this.fields, required this.submit, this.done, this.label, this.value, this.check, this.onSent});
  final String title, action, submit;
  final String? intro, done;

  /// The answers, read when they are sent.
  final Map<String, Object?> Function() values;
  final List<Widget> Function(BuildContext context, ErrorOf error) fields;

  /// Beside the button: what it adds up to.
  final String? label, value;

  /// Something to put right first, such as files still on their way.
  final String? Function()? check;
  final void Function(BuildContext context, Answer answer)? onSent;

  @override
  State<FormScreen> createState() => _FormScreenState();
}

class _FormScreenState extends State<FormScreen> {
  Map<String, String> _errors = const {};
  String? _error;

  String? _of(String field) => _errors[field] ?? _errors.entries.where((e) => e.key.startsWith('$field.')).firstOrNull?.value;

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    final wait = widget.check?.call();
    if (wait != null) return say(context, wait);
    setState(() => _errors = const {});
    final app = context.appNow;
    final answer = await app.api.act(widget.action, widget.values());
    if (!mounted) return;
    if (!answer.ok) {
      setState(() {
        _errors = answer.fieldErrors;
        _error = answer.fieldErrors.isEmpty ? answer.error : null;
      });
      return say(context, answer.fieldErrors.values.firstOrNull ?? answer.error ?? '');
    }
    app.changed();
    if (widget.done != null) say(context, widget.done!);
    if (widget.onSent != null) return widget.onSent!(context, answer);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => SubPage(
        title: widget.title,
        close: true,
        bottom: BottomBar(label: widget.label, value: widget.value, child: ActButton(widget.submit, act: _send)),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          child: Centered(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (widget.intro != null) Padding(padding: const EdgeInsets.only(bottom: 18), child: Text(widget.intro!, style: context.text.bodyMedium!.copyWith(color: context.c.mutedForeground))),
              if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Note(_error!, tone: Tone.danger)),
              ...widget.fields(context, _of),
            ]),
          ),
        ),
      );
}

/// Several of a list, such as the districts someone travels to.
class ManyChips extends StatelessWidget {
  const ManyChips({super.key, required this.label, required this.choices, required this.chosen, required this.onChanged, this.iconOf, this.hint, this.error, this.bottom = 18});
  final String label;
  final List<Choice<String>> choices;
  final Set<String> chosen;
  final ValueChanged<Set<String>> onChanged;
  final IconData Function(String value)? iconOf;
  final String? hint, error;
  final double bottom;

  @override
  Widget build(BuildContext context) => Labelled(
        label: label,
        hint: hint,
        error: error,
        answer: (chosen.toList()..sort()).join(','),
        bottom: bottom,
        child: Chips<String>(soft: true, iconOf: iconOf, choices: choices, chosen: chosen, onTap: (v) => onChanged(chosen.contains(v) ? ({...chosen}..remove(v)) : {...chosen, v})),
      );
}

List<Choice<String>> districtChoices(BuildContext context) => [for (final d in districts) (value: d, label: context.t(d))];

/// A page that reads one of the website's screens and scrolls.
class ReadPage extends StatelessWidget {
  const ReadPage({super.key, required this.title, required this.screen, this.params = const {}, required this.builder, this.bottom, this.actions});
  final String title, screen;
  final Map<String, Object?> params;
  final List<Widget> Function(BuildContext context, Json data) builder;
  final Widget? Function(BuildContext context, Json data)? bottom;
  final List<Widget> Function(BuildContext context, Json data)? actions;

  @override
  Widget build(BuildContext context) => Loaded(
        screen: screen,
        params: params,
        frame: (context, state) => SubPage(title: title, body: state),
        builder: (context, data, refresh) {
          final json = (data as Map).cast<String, dynamic>();
          return SubPage(
            title: title,
            actions: actions?.call(context, json) ?? const [],
            bottom: bottom?.call(context, json),
            body: RefreshIndicator(
              onRefresh: refresh,
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 18, 20, 36), children: [
                Centered(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: builder(context, json))),
              ]),
            ),
          );
        },
      );
}
