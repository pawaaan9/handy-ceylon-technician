import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../base/theme.dart';

/// Text with links and bold parts, as the website writes them: "Read the <a>terms</a>", "Sent to <b>077…</b>".
class Rich extends StatefulWidget {
  const Rich(this.text, {super.key, this.links = const {}, this.style, this.align});
  final String text;
  final Map<String, VoidCallback> links;
  final TextStyle? style;
  final TextAlign? align;
  @override
  State<Rich> createState() => _RichState();
}

class _RichState extends State<Rich> {
  final _taps = <TapGestureRecognizer>[];

  void _clear() {
    for (final tap in _taps) {
      tap.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final parts = <InlineSpan>[];
    var at = 0;
    for (final m in RegExp(r'<(\w+)>(.*?)</\1>').allMatches(widget.text)) {
      parts.add(TextSpan(text: widget.text.substring(at, m.start)));
      final link = widget.links[m[1]];
      if (link == null) {
        parts.add(TextSpan(text: m[2], style: const TextStyle(fontWeight: FontWeight.w600)));
      } else {
        final tap = TapGestureRecognizer()..onTap = link;
        _taps.add(tap);
        parts.add(TextSpan(text: m[2], recognizer: tap, style: TextStyle(color: context.c.primary, fontWeight: FontWeight.w600)));
      }
      at = m.end;
    }
    parts.add(TextSpan(text: widget.text.substring(at)));
    return Text.rich(TextSpan(children: parts), style: widget.style ?? context.text.bodyMedium, textAlign: widget.align);
  }
}
