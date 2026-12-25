import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../base/app.dart';
import '../base/format.dart';
import '../base/theme.dart';

enum Tone { brand, neutral, info, success, warning, urgent, danger }

/// A tone's soft background and the text that reads on it.
({Color back, Color text}) toneOf(BuildContext context, Tone tone) {
  final c = context.c;
  return switch (tone) {
    Tone.brand => (back: c.accent, text: c.isLight ? c.onAccent : c.primary),
    Tone.neutral => (back: c.muted, text: c.foreground),
    Tone.info => (back: c.sky, text: c.onSky),
    Tone.success => (back: c.successSoft, text: c.success),
    Tone.warning => (back: c.sand, text: c.isLight ? const Color(0xFF6B4310) : c.highlight),
    Tone.urgent => (back: c.urgentSoft, text: c.urgent),
    Tone.danger => (back: c.isLight ? const Color(0xFFFCE8E8) : const Color(0xFF3A171B), text: c.destructive),
  };
}

extension on HandyColors {
  bool get isLight => identical(this, HandyColors.light);
}

enum Look { filled, outline, soft, urgent, plain, danger }

class HandyButton extends StatelessWidget {
  const HandyButton(this.label, {super.key, required this.onPressed, this.look = Look.filled, this.icon, this.trailing, this.busy = false, this.expand = true, this.small = false});

  final String label;
  final VoidCallback? onPressed;
  final Look look;
  final IconData? icon, trailing;
  final bool busy, expand, small;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (back, front, side) = switch (look) {
      Look.filled => (c.primary, c.onPrimary, null),
      Look.urgent => (c.urgent, c.onUrgent, null),
      Look.soft => (c.accent, toneOf(context, Tone.brand).text, null),
      Look.outline => (c.card, c.foreground, c.input),
      Look.plain => (Colors.transparent, c.primary, null),
      Look.danger => (Colors.transparent, c.destructive, c.input),
    };
    final off = onPressed == null && !busy;
    final style = (small ? context.text.labelMedium : context.text.labelLarge)!.copyWith(color: front);
    final button = Material(
      color: back,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(small ? 12 : Corners.medium), side: side == null ? BorderSide.none : BorderSide(color: side)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy ? null : onPressed,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: small ? 40 : 52),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20, vertical: small ? 8 : 12),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  Padding(padding: const EdgeInsets.only(right: 10), child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: front)))
                else if (icon != null)
                  Padding(padding: const EdgeInsets.only(right: 9), child: Icon(icon, size: small ? 17 : 19, color: front)),
                Flexible(child: Text(label, style: style, textAlign: TextAlign.center)),
                if (trailing != null) Padding(padding: const EdgeInsets.only(left: 9), child: Icon(trailing, size: 19, color: front)),
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(button: true, enabled: !off, child: Opacity(opacity: off ? 0.5 : 1, child: button));
  }
}

/// A second action beside a page's main button, as tall as it is.
class SquareButton extends StatelessWidget {
  const SquareButton(this.icon, {super.key, required this.label, required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: Material(
            color: context.c.card,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Corners.medium), side: BorderSide(color: context.c.border)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(onTap: onPressed, child: SizedBox.square(dimension: 52, child: Icon(icon, size: 21, color: toneOf(context, Tone.brand).text))),
          ),
        ),
      );
}

/// A name with the mark of a checked technician right after its last word.
class VerifiedName extends StatelessWidget {
  const VerifiedName(this.name, {super.key, required this.verified, this.style});
  final String name;
  final bool verified;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(text: name, children: [
          // A character of the icon font after a no-break space, so the mark never starts a line of its own.
          if (verified)
            TextSpan(
              text: '\u00A0${String.fromCharCode(LucideIcons.shieldCheck.codePoint)}',
              semanticsLabel: ', ${context.t('Verified by Handy Ceylon')}',
              style: TextStyle(fontFamily: LucideIcons.shieldCheck.fontFamily, package: LucideIcons.shieldCheck.fontPackage, color: context.c.primary, fontSize: 16, fontWeight: FontWeight.normal),
            ),
        ]),
        style: style ?? context.text.titleMedium,
      );
}

/// A round icon button, such as "back" or "close".
class RoundButton extends StatelessWidget {
  const RoundButton(this.icon, {super.key, required this.onPressed, required this.label, this.back, this.front, this.dot = false, this.size = 44});
  final IconData icon;
  final VoidCallback? onPressed;
  final String label;
  final Color? back, front;
  final bool dot;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Semantics(
          button: true,
          label: label,
          child: Material(
            color: back ?? Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox.square(
                dimension: size,
                child: Stack(alignment: Alignment.center, children: [
                  Icon(icon, size: 22, color: front ?? context.c.foreground),
                  if (dot)
                    Positioned(
                      top: size * 0.22,
                      right: size * 0.22,
                      child: Container(width: 10, height: 10, decoration: BoxDecoration(color: context.c.urgent, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5))),
                    ),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// A rounded card. With [onTap] the whole card is a button.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.color, this.outlined = true, this.selected = false, this.radius = Corners.large});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? color;
  final bool outlined, selected;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: selected ? c.accent : color ?? c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: selected ? BorderSide(color: c.primary, width: 1.5) : outlined ? BorderSide(color: c.border) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? Padding(padding: padding, child: child) : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// A short status in a coloured pill.
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.tone = Tone.neutral, this.icon});
  final String label;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = toneOf(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: colors.back, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) Padding(padding: const EdgeInsets.only(right: 5), child: Icon(icon, size: 13, color: colors.text)),
        Flexible(child: Text(label, style: context.text.labelMedium!.copyWith(color: colors.text, fontSize: 12))),
      ]),
    );
  }
}

/// A boxed remark: information, a warning or what went wrong.
class Note extends StatelessWidget {
  const Note(this.body, {super.key, this.title, this.tone = Tone.info, this.icon, this.action, this.onAction});
  final String body;
  final String? title, action;
  final Tone tone;
  final IconData? icon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = toneOf(context, tone);
    final symbol = icon ??
        switch (tone) {
          Tone.danger || Tone.urgent || Tone.warning => LucideIcons.triangleAlert,
          Tone.success => LucideIcons.circleCheck,
          _ => LucideIcons.info,
        };
    return Semantics(
      liveRegion: tone == Tone.danger,
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: colors.back, borderRadius: BorderRadius.circular(Corners.medium)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(symbol, size: 19, color: colors.text)),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (title != null) Text(title!, style: context.text.titleMedium!.copyWith(color: colors.text)),
              if (body.isNotEmpty) Text(body, style: context.text.bodyMedium!.copyWith(color: colors.text)),
              if (action != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: TextLink(action!, onTap: onAction, color: colors.text),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class TextLink extends StatelessWidget {
  const TextLink(this.label, {super.key, required this.onTap, this.color, this.icon});
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.c.primary;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) Padding(padding: const EdgeInsets.only(right: 6), child: Icon(icon, size: 17, color: ink)),
            Flexible(child: Text(label, style: context.text.labelLarge!.copyWith(color: ink, fontSize: 14))),
          ]),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction, this.trailing, this.top = 28});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final Widget? trailing;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 10),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(title, style: context.text.titleLarge))),
          if (trailing != null) trailing!,
          if (action != null) TextLink(action!, onTap: onAction),
        ]),
      );
}

/// A person's photo, or their initials.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.photo, this.size = 48, this.online, this.ring});
  final String name;
  final String? photo;
  final double size;
  final bool? online;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final initials = Container(
      color: Color.alphaBlend(c.primary.withValues(alpha: 0.1), c.accent), // a little deeper than a chosen card, so it shows there too
      alignment: Alignment.center,
      child: name.trim().isEmpty
          ? Icon(LucideIcons.user, size: size * 0.46, color: toneOf(context, Tone.brand).text)
          : Text(initialsOf(name), style: context.text.titleMedium!.copyWith(fontSize: size * 0.34, height: 1, color: toneOf(context, Tone.brand).text)),
    );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(children: [
          Positioned.fill(
            child: Container(
              padding: EdgeInsets.all(ring == null ? 0 : 2.5),
              decoration: BoxDecoration(shape: BoxShape.circle, border: ring == null ? null : Border.all(color: ring!, width: 2)),
              child: ClipOval(
                child: photo == null
                    ? initials
                    : Image.network(photo!, fit: BoxFit.cover, cacheWidth: (size * 3).round(), errorBuilder: (_, _, _) => initials, frameBuilder: (_, image, frame, now) => frame == null && !now ? initials : image),
              ),
            ),
          ),
          if (online != null)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: size * 0.27,
                height: size * 0.27,
                decoration: BoxDecoration(color: online! ? c.success : c.mutedForeground, shape: BoxShape.circle, border: Border.all(color: c.card, width: 2)),
              ),
            ),
        ]),
      ),
    );
  }
}

/// "★ 4.8 (12)", or "New" for someone without reviews yet.
class RatingLine extends StatelessWidget {
  const RatingLine({super.key, required this.average, required this.count, this.jobs, this.color});
  final double average;
  final int count;
  final int? jobs;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = context.text.bodySmall!.copyWith(color: color ?? context.c.mutedForeground, fontSize: 13);
    final rating = count == 0 ? context.t('No reviews yet') : '${average.toStringAsFixed(1)} ($count)';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (count > 0) Padding(padding: const EdgeInsets.only(right: 4), child: Icon(Icons.star_rounded, size: 17, color: context.c.star)),
      Flexible(child: Text([rating, if (jobs != null && jobs! > 0) context.tn(jobs!, '{n} job', '{n} jobs')].join(' · '), style: style)),
    ]);
  }
}

class Stars extends StatelessWidget {
  const Stars(this.rating, {super.key, this.size = 18, this.onChanged});
  final int rating;
  final double size;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          onChanged == null
              ? Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: i <= rating ? context.c.star : context.c.input)
              : IconButton(
                  tooltip: context.tn(i, '{n} star', '{n} stars'),
                  onPressed: () => onChanged!(i),
                  icon: Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: i <= rating ? context.c.star : context.c.mutedForeground),
                ),
      ]);
}

/// A fact with a small icon: "📍 Kandy".
class IconLine extends StatelessWidget {
  const IconLine(this.icon, this.text, {super.key, this.color, this.strong = false});
  final IconData icon;
  final String text;
  final Color? color;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 16, color: color ?? context.c.mutedForeground)),
          const SizedBox(width: 9),
          Expanded(child: Text(text, style: context.text.bodyMedium!.copyWith(color: color ?? (strong ? context.c.foreground : context.c.mutedForeground), fontWeight: strong ? FontWeight.w600 : null))),
        ]),
      );
}

/// A label with its value on the right, as in a bill.
class Row2 extends StatelessWidget {
  const Row2(this.label, this.value, {super.key, this.strong = false, this.color});
  final String label, value;
  final bool strong;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = strong ? context.text.titleMedium! : context.text.bodyMedium!;
    // Order numbers and the like would leave no room for their label.
    if (value.length > 18 && !value.contains(' ')) return SizedBox(width: double.infinity, child: Detail(label, value));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(label, style: style.copyWith(color: strong ? null : context.c.mutedForeground))),
        const SizedBox(width: 16),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.52),
          child: Text(value, textAlign: TextAlign.end, style: style.copyWith(fontWeight: strong ? FontWeight.w700 : FontWeight.w600, color: color)),
        ),
      ]),
    );
  }
}

/// A heading with text under it, for a job's or a person's details.
class Detail extends StatelessWidget {
  const Detail(this.label, this.value, {super.key});
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) => value == null || value!.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: context.text.bodySmall),
            const SizedBox(height: 2),
            SelectionArea(child: Text(value!, style: context.text.bodyLarge)),
          ]),
        );
}

/// The parts of a job or a form, done ones filled.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.count, required this.done, this.half = false, this.color, this.back});
  final int count, done;

  /// The next part is under way.
  final bool half;
  final Color? color, back;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: i < done ? 1 : (half && i == done ? 0.45 : 0), minHeight: 5, color: color ?? context.c.primary, backgroundColor: back ?? context.c.muted),
            ),
          ),
        ],
      ]);
}

/// The Handy Ceylon mark: a house whose walls are an H.
class HandyMark extends StatelessWidget {
  const HandyMark({super.key, this.size = 36, this.back, this.front});
  final double size;
  final Color? back, front;

  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size, child: CustomPaint(painter: _Mark(back ?? context.c.brand, front ?? Colors.white)));
}

class _Mark extends CustomPainter {
  const _Mark(this.back, this.front);
  final Color back, front;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 32, 32), const Radius.circular(8)), Paint()..color = back);
    final line = Paint()
      ..color = front
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.25
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(Path()..moveTo(7.5, 14.5)..lineTo(16, 8)..lineTo(24.5, 14.5), line);
    canvas.drawPath(Path()..moveTo(11.5, 15)..lineTo(11.5, 24)..moveTo(20.5, 15)..lineTo(20.5, 24)..moveTo(11.5, 19.5)..lineTo(20.5, 19.5), line);
  }

  @override
  bool shouldRepaint(_Mark old) => old.back != back || old.front != front;
}

/// Says something at the bottom of the screen for a moment.
void say(BuildContext context, String message, {String? action, VoidCallback? onAction}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null || message.isEmpty) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}), duration: const Duration(seconds: 4), persist: false));
}

/// A gap between things in a column.
const gap4 = SizedBox(height: 4), gap8 = SizedBox(height: 8), gap12 = SizedBox(height: 12), gap16 = SizedBox(height: 16), gap24 = SizedBox(height: 24);
