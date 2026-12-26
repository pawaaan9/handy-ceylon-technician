import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../base/app.dart';
import '../base/format.dart';
import '../base/labels.dart';
import '../base/theme.dart';
import 'basics.dart';

/// A label, the control, and a hint or what's wrong under it.
class Labelled extends StatefulWidget {
  const Labelled({super.key, required this.label, required this.child, this.hint, this.error, this.answer, this.trailing, this.bottom = 18});
  final String label;
  final Widget child;
  final String? hint, error;

  /// The answer the error is about. Once it changes, the error is no longer shown.
  final Object? answer;
  final Widget? trailing;
  final double bottom;

  @override
  State<Labelled> createState() => _LabelledState();
}

class _LabelledState extends State<Labelled> {
  late Object? _wrong;

  @override
  void initState() {
    super.initState();
    _wrong = widget.answer;
  }

  @override
  void didUpdateWidget(Labelled old) {
    super.didUpdateWidget(old);
    if (widget.error != old.error) _wrong = widget.answer;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, error = w.answer == _wrong ? w.error : null;
    return Padding(
      padding: EdgeInsets.only(bottom: w.bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (w.label.isNotEmpty) Row(children: [Expanded(child: Text(w.label, style: context.text.titleSmall)), if (w.trailing != null) w.trailing!]),
        if (w.label.isNotEmpty) const SizedBox(height: 7),
        w.child,
        if (error != null)
          Padding(padding: const EdgeInsets.only(top: 6, left: 2), child: Semantics(liveRegion: true, child: Text(error, style: context.text.bodySmall!.copyWith(color: context.c.destructive, fontWeight: FontWeight.w500))))
        else if (w.hint != null)
          Padding(padding: const EdgeInsets.only(top: 6, left: 2), child: Text(w.hint!, style: context.text.bodySmall)),
      ]),
    );
  }
}

class HandyField extends StatefulWidget {
  const HandyField({
    super.key, required this.label, required this.controller, this.hint, this.example, this.error, this.lines = 1, this.max, this.keyboard, this.secret = false,
    this.action, this.onDone, this.autofill, this.prefix, this.capital = TextCapitalization.none, this.enabled = true, this.onChanged, this.digits = false, this.bottom = 18, this.autofocus = false,
  });
  final String label;
  final TextEditingController controller;
  final String? hint, example, error, prefix;
  final int lines;
  final int? max;
  final TextInputType? keyboard;
  final bool secret, enabled, digits, autofocus;
  final TextInputAction? action;
  final VoidCallback? onDone;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofill;
  final TextCapitalization capital;
  final double bottom;

  @override
  State<HandyField> createState() => _HandyFieldState();
}

class _HandyFieldState extends State<HandyField> {
  bool _hidden = true;

  /// What was typed when the error came: once that changes, it is being put right.
  late String _wrong;

  @override
  void initState() {
    super.initState();
    _wrong = widget.controller.text;
  }

  @override
  void didUpdateWidget(HandyField old) {
    super.didUpdateWidget(old);
    if (widget.error != old.error) _wrong = widget.controller.text;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, error = w.controller.text == _wrong ? w.error : null;
    return Labelled(
      label: w.label,
      hint: w.hint,
      error: error,
      bottom: w.bottom,
      child: Semantics(
        label: w.label,
        child: TextField(
          controller: w.controller,
          enabled: w.enabled,
          autofocus: w.autofocus,
          minLines: w.lines,
          maxLines: w.secret || w.lines == 1 ? 1 : w.lines + 5,
          maxLength: w.max,
          obscureText: w.secret && _hidden,
          autocorrect: !w.secret && w.keyboard != TextInputType.emailAddress,
          enableSuggestions: !w.secret,
          keyboardType: w.digits ? TextInputType.number : w.keyboard ?? (w.lines > 1 ? TextInputType.multiline : null),
          inputFormatters: [if (w.digits) FilteringTextInputFormatter.digitsOnly],
          textInputAction: w.action ?? (w.lines > 1 ? TextInputAction.newline : TextInputAction.next),
          textCapitalization: w.lines > 1 ? TextCapitalization.sentences : w.capital,
          autofillHints: w.autofill,
          onSubmitted: w.onDone == null ? null : (_) => w.onDone!(),
          onChanged: (text) {
            if (w.error != null) setState(() {});
            w.onChanged?.call(text);
          },
          style: context.text.bodyLarge,
          decoration: InputDecoration(
            hintText: w.example,
            hintMaxLines: 3,
            prefixIcon: w.prefix == null ? null : Padding(padding: const EdgeInsets.only(left: 16, right: 8), child: Text(w.prefix!, style: context.text.titleMedium!.copyWith(color: context.c.mutedForeground))),
            prefixIconConstraints: const BoxConstraints(),
            // The border turns red; the words are below, where long ones have room.
            enabledBorder: error == null ? null : OutlineInputBorder(borderRadius: BorderRadius.circular(Corners.medium), borderSide: BorderSide(color: context.c.destructive)),
            counterText: w.max != null && w.lines > 1 ? null : '',
            suffixIcon: w.secret
                ? IconButton(tooltip: context.t(_hidden ? 'Show password' : 'Hide password'), icon: Icon(_hidden ? LucideIcons.eye : LucideIcons.eyeOff, size: 20, color: context.c.mutedForeground), onPressed: () => setState(() => _hidden = !_hidden))
                : null,
          ),
        ),
      ),
    );
  }
}

typedef Choice<T> = ({T value, String label});

/// Rounded choices that wrap onto more lines. The chosen one is filled and ticked.
class Chips<T> extends StatelessWidget {
  const Chips({super.key, required this.choices, required this.chosen, required this.onTap, this.scroll = false, this.soft = false, this.iconOf});
  final List<Choice<T>> choices;
  final Set<T> chosen;
  final ValueChanged<T> onTap;

  /// One line that scrolls sideways.
  final bool scroll;

  /// Quieter, for lists where most of the choices may be on at once.
  final bool soft;

  /// A picture for each choice; a tick takes its place when it is chosen.
  final IconData Function(T value)? iconOf;

  @override
  Widget build(BuildContext context) {
    final chips = [for (final choice in choices) PickChip(choice.label, icon: iconOf?.call(choice.value), soft: soft, on: chosen.contains(choice.value), onTap: () => onTap(choice.value))];
    if (!scroll) return Wrap(spacing: 8, runSpacing: 8, children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(children: [for (final (i, chip) in chips.indexed) Padding(padding: EdgeInsets.only(left: i == 0 ? 0 : 8), child: chip)]),
    );
  }
}

class PickChip extends StatelessWidget {
  const PickChip(this.label, {super.key, required this.on, required this.onTap, this.icon, this.soft = false});
  final String label;
  final bool on, soft;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ink = !on ? c.foreground : soft ? c.onAccent : c.onUrgent;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: !on ? c.card : soft ? c.accent : c.urgent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: !on ? c.input : soft ? c.primary : c.urgent)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (on || icon != null) Padding(padding: const EdgeInsets.only(right: 7), child: Icon(on ? LucideIcons.check : icon, size: 16, color: ink)),
                Flexible(child: Text(label, style: context.text.titleSmall!.copyWith(color: ink))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A big choice with an icon and a line about it.
class OptionCard extends StatelessWidget {
  const OptionCard({super.key, required this.title, this.body, this.icon, required this.on, required this.onTap, this.urgent = false, this.trailing});
  final String title;
  final String? body;
  final IconData? icon;
  final bool on, urgent;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      selected: on,
      button: true,
      child: Panel(
        onTap: onTap,
        selected: on,
        radius: Corners.medium,
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          if (icon != null)
            Container(
              width: 46,
              height: 46,
              margin: const EdgeInsets.only(right: 13),
              decoration: BoxDecoration(color: on ? (urgent ? c.urgent : c.primary) : c.muted, borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, size: 21, color: on ? (urgent ? c.onUrgent : c.onPrimary) : c.foreground),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.text.titleMedium),
              if (body != null) Text(body!, style: context.text.bodySmall),
            ]),
          ),
          if (trailing != null) trailing!,
        ]),
      ),
    );
  }
}

/// Picks one from a longer list, in a sheet with a search box when it's long.
class PickField<T> extends StatelessWidget {
  const PickField({super.key, required this.label, required this.choices, required this.value, required this.onChanged, this.placeholder, this.error, this.hint, this.bottom = 18});
  final String label;
  final List<Choice<T>> choices;
  final T? value;
  final ValueChanged<T> onChanged;
  final String? placeholder, error, hint;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final chosen = choices.where((o) => o.value == value).firstOrNull;
    return Labelled(
      label: label,
      error: error,
      answer: value,
      hint: hint,
      bottom: bottom,
      child: Material(
        color: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Corners.medium), side: BorderSide(color: error != null && chosen == null ? c.destructive : c.input)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            FocusScope.of(context).unfocus();
            final picked = await pickFrom(context, title: label, choices: choices, value: value);
            if (picked != null) onChanged(picked);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(children: [
              Expanded(child: Text(chosen?.label ?? placeholder ?? context.t('Choose'), style: context.text.bodyLarge!.copyWith(color: chosen == null ? c.mutedForeground : null))),
              Icon(LucideIcons.chevronDown, size: 19, color: c.mutedForeground),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<T?> pickFrom<T>(BuildContext context, {required String title, required List<Choice<T>> choices, T? value}) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PickSheet<T>(title: title, choices: choices, value: value),
    );

class _PickSheet<T> extends StatefulWidget {
  const _PickSheet({required this.title, required this.choices, this.value});
  final String title;
  final List<Choice<T>> choices;
  final T? value;
  @override
  State<_PickSheet<T>> createState() => _PickSheetState<T>();
}

class _PickSheetState<T> extends State<_PickSheet<T>> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final shown = [for (final o in widget.choices) if (o.label.toLowerCase().contains(_search.toLowerCase())) o];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 10), child: Text(widget.title, style: context.text.titleLarge)),
          if (widget.choices.length > 9)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: TextField(onChanged: (v) => setState(() => _search = v), decoration: InputDecoration(hintText: context.t('Search'), prefixIcon: const Icon(LucideIcons.search, size: 19))),
            ),
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 20), children: [
              for (final o in shown)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(o.label, style: context.text.bodyLarge!.copyWith(fontWeight: o.value == widget.value ? FontWeight.w600 : null)),
                  trailing: o.value == widget.value ? Icon(LucideIcons.check, size: 20, color: context.c.primary) : null,
                  onTap: () => Navigator.of(context).pop(o.value),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A row of days to choose from; the chosen one sits in a circle. Moves a week at a time.
class DayStrip extends StatefulWidget {
  const DayStrip({super.key, required this.value, required this.onChanged, required this.first, required this.last, this.off});
  final String? value;
  final ValueChanged<String> onChanged;
  final String first, last;

  /// Days that can't be chosen.
  final bool Function(String day)? off;
  @override
  State<DayStrip> createState() => _DayStripState();
}

class _DayStripState extends State<DayStrip> {
  late String _monday = _mondayOf(widget.value ?? widget.first);
  static String _mondayOf(String day) => addDays(day, 1 - dateOf(day).weekday);

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final lang = context.app.lang;
    final days = [for (var i = 0; i < 7; i++) addDays(_monday, i)];
    final before = _monday.compareTo(widget.first) > 0, after = days.last.compareTo(widget.last) < 0;
    return Column(children: [
      Row(children: [
        Expanded(child: Text('${formatShortDay(days.first, lang)} – ${formatShortDay(days.last, lang)}', style: context.text.titleMedium)),
        RoundButton(LucideIcons.chevronLeft, label: context.t('Previous week'), onPressed: before ? () => setState(() => _monday = addDays(_monday, -7)) : null, front: before ? null : c.input),
        RoundButton(LucideIcons.chevronRight, label: context.t('Next week'), onPressed: after ? () => setState(() => _monday = addDays(_monday, 7)) : null, front: after ? null : c.input),
      ]),
      const SizedBox(height: 4),
      Row(children: [
        for (final day in days)
          Expanded(
            child: Builder(builder: (context) {
              final off = day.compareTo(widget.first) < 0 || day.compareTo(widget.last) > 0 || (widget.off?.call(day) ?? false);
              final on = day == widget.value;
              return Semantics(
                button: true,
                selected: on,
                enabled: !off,
                label: formatDay(day, lang),
                excludeSemantics: true,
                child: InkWell(
                  onTap: off ? null : () => widget.onChanged(day),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(children: [
                      FittedBox(child: Text(context.t(shortWeekdayLabels[weekdayOf(day)]!), style: context.text.bodySmall!.copyWith(fontSize: 11.5))),
                      const SizedBox(height: 5),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: on ? c.highlight : c.highlight.withValues(alpha: 0), shape: BoxShape.circle),
                        child: Text('${dateOf(day).day}', style: context.text.titleMedium!.copyWith(color: on ? const Color(0xFF3B2405) : off ? c.input : c.foreground, decoration: off ? TextDecoration.lineThrough : null)),
                      ),
                    ]),
                  ),
                ),
              );
            }),
          ),
      ]),
    ]);
  }
}

/// A day with a part of the day.
class SlotPicker extends StatelessWidget {
  const SlotPicker({super.key, required this.day, required this.slot, required this.onDay, required this.onSlot, this.daysAhead = 30, this.dayError, this.slotError, this.off});
  final String? day, slot;
  final ValueChanged<String> onDay, onSlot;
  final int daysAhead;
  final String? dayError, slotError;
  final bool Function(String day)? off;

  @override
  Widget build(BuildContext context) {
    final today = colomboToday();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Labelled(label: '', error: dayError, bottom: 14, child: DayStrip(value: day, onChanged: onDay, first: today, last: addDays(today, daysAhead), off: off)),
      Labelled(
        label: '',
        error: slotError,
        child: Chips<String>(choices: [for (final e in timeSlotLabels.entries) (value: e.key, label: context.t(e.value))], chosen: {if (slot != null) slot!}, onTap: onSlot),
      ),
    ]);
  }
}

/// A line with a switch at its end.
class SwitchLine extends StatelessWidget {
  const SwitchLine({super.key, required this.label, this.body, required this.value, required this.onChanged, this.error});
  final String label;
  final String? body, error;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged!(!value),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: context.text.titleMedium),
                  if (body != null) Text(body!, style: context.text.bodySmall),
                  if (error != null) Text(error!, style: context.text.bodySmall!.copyWith(color: context.c.destructive)),
                ]),
              ),
              const SizedBox(width: 12),
              Switch.adaptive(value: value, onChanged: onChanged, activeTrackColor: context.c.primary),
            ]),
          ),
        ),
      );
}
