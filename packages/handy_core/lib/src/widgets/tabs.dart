import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../base/app.dart';
import '../base/theme.dart';
import 'basics.dart';

typedef TabItem = ({IconData icon, String label, int badge});

/// The main pages with the bar that moves between them. The pages go on behind the bar's roof and round corners.
class TabsFrame extends StatelessWidget {
  const TabsFrame({super.key, required this.items, required this.pages, required this.current, required this.onTap});
  final List<TabItem> items;
  final List<WidgetBuilder> pages;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: true,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(bottom: math.max(0, MediaQuery.paddingOf(context).bottom - TabsBar.over)),
            child: MediaQuery.removePadding(context: context, removeBottom: true, child: _Pages(current: current, pages: pages)),
          ),
        ),
        bottomNavigationBar: TabsBar(items: items, current: current, onTap: onTap),
      );
}

/// Each page is built when first opened and keeps its place; only the open one refreshes itself.
class _Pages extends StatefulWidget {
  const _Pages({required this.current, required this.pages});
  final int current;
  final List<WidgetBuilder> pages;
  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  final _opened = <int>{};

  @override
  Widget build(BuildContext context) {
    _opened.add(widget.current);
    return IndexedStack(
      index: widget.current,
      children: [
        for (var i = 0; i < widget.pages.length; i++)
          TickerMode(enabled: i == widget.current, child: _opened.contains(i) ? Builder(builder: widget.pages[i]) : const SizedBox.shrink()),
      ],
    );
  }
}

/// The house of our logo stands on the open tab, and the bar's edge is raised around its roof.
/// Moving to another tab, it ducks into the bar, goes along it and comes up again.
class TabsBar extends StatefulWidget {
  const TabsBar({super.key, required this.items, required this.current, required this.onTap});
  final List<TabItem> items;
  final int current;
  final ValueChanged<int> onTap;

  /// How much of the bar's height, from its top, pages may show behind: less than the space every page ends with.
  static const over = 30.0;

  @override
  State<TabsBar> createState() => _TabsBarState();
}

class _TabsBarState extends State<TabsBar> with SingleTickerProviderStateMixin {
  late final _way = AnimationController(vsync: this, value: 1);
  late double _from = widget.current.toDouble();

  /// Where the house is, in tabs from the start.
  double get _at => _from + (widget.current - _from) * Curves.easeInOutCubic.transform(_way.value);

  /// 1 when it stands on a tab, less while it is on its way, and for a moment more when it arrives.
  double get _up {
    final t = _way.value;
    return t < 0.3 ? 1 - Curves.easeOut.transform(t / 0.3) : t < 0.55 ? 0 : Curves.easeOutBack.transform((t - 0.55) / 0.45);
  }

  @override
  void didUpdateWidget(TabsBar old) {
    super.didUpdateWidget(old);
    if (old.current == widget.current) return;
    final t = _way.value;
    _from = _from + (old.current - _from) * Curves.easeInOutCubic.transform(t); // from where it is, also when it was still going
    if (MediaQuery.disableAnimationsOf(context)) {
      _way.value = 1;
    } else {
      _way.duration = Duration(milliseconds: 340 + 50 * (widget.current - _from).abs().round());
      unawaited(_way.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  void _tap(int i) {
    if (i != widget.current) unawaited(HapticFeedback.selectionClick());
    widget.onTap(i);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // Clear of the phone's own buttons or line at the bottom.
    final below = MediaQuery.viewPaddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, space) {
        final wide = math.min(space.maxWidth, 560.0) - 12;
        final start = (space.maxWidth - wide) / 2, each = wide / widget.items.length;
        return AnimatedBuilder(
          animation: _way,
          builder: (context, _) => CustomPaint(
            painter: _Ground(
              x: start + each * (_at + 0.5),
              up: _up,
              bar: c.card,
              edge: context.isDark ? c.input : c.border,
              shadow: c.navy.withValues(alpha: context.isDark ? 0.5 : 0.1),
              house: c.primary,
              roof: c.highlight,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: EdgeInsets.fromLTRB(start, 0, start, below > 36 ? below + 4 : math.max(8, below - 3)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final (i, item) in widget.items.indexed) Expanded(child: _tab(context, i, item))]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tab(BuildContext context, int i, TabItem item) {
    final c = context.c, open = i == widget.current;
    // How much of the house is behind this icon just now.
    final housed = (1 - (_at - i).abs() * 1.6).clamp(0.0, 1.0) * _up.clamp(0.0, 1.0);
    final label = context.text.labelSmall!.copyWith(height: 1.25);
    return Semantics(
      selected: open,
      button: true,
      label: item.badge > 0 ? '${item.label}, ${context.tn(item.badge, '{n} new', '{n} new')}' : item.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => _tap(i),
        radius: 40,
        // The house moving is the answer to a tap.
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: _Ground.floor + 5,
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.only(top: 29 - 4 * housed),
                child: Badge(
                  isLabelVisible: item.badge > 0,
                  label: Text(item.badge > 99 ? '99+' : '${item.badge}'),
                  backgroundColor: c.urgent,
                  textColor: c.onUrgent,
                  offset: Offset(7 + 5 * housed, -6 - 3 * housed),
                  child: Icon(item.icon, size: 21, color: Color.lerp(c.mutedForeground, c.onPrimary, housed)),
                ),
              ),
            ),
          ),
          // Always whole: a long word in Sinhala or Tamil gets smaller instead of breaking.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(item.label, maxLines: 1, style: label.copyWith(color: open ? toneOf(context, Tone.brand).text : c.mutedForeground, fontWeight: open ? FontWeight.w700 : null)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The bar, raised in the shape of a roof where the house is, and the house itself.
class _Ground extends CustomPainter {
  const _Ground({required this.x, required this.up, required this.bar, required this.edge, required this.shadow, required this.house, required this.roof});
  final double x, up;
  final Color bar, edge, shadow, house, roof;

  /// Down from the top: where the bar's own edge is, and what the house stands on.
  static const top = 18.0, floor = 53.0;
  static const _corner = 26.0;

  /// The roof falls this much for each step to the side.
  static const _slope = 0.68;

  /// How high the edge is raised, how much of the ridge is round, and how far from the middle the edge starts to rise.
  static const _rise = 17.5, _ridge = 7.0, _foot = (_rise + _ridge * _slope / 2) / _slope;

  /// Straight lines between the points, turning softly at each of them.
  static Path _soft(List<(Offset, double)> points) {
    final path = Path();
    for (final (i, (p, r)) in points.indexed) {
      final a = points[(i - 1 + points.length) % points.length].$1, b = points[(i + 1) % points.length].$1;
      final into = p + (a - p) / (a - p).distance * r, out = p + (b - p) / (b - p).distance * r;
      i == 0 ? path.moveTo(into.dx, into.dy) : path.lineTo(into.dx, into.dy);
      path.quadraticBezierTo(p.dx, p.dy, out.dx, out.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Half of the bar's edge, from the side to the middle of the ridge; [flip] gives the other half.
    void half(Path path, double x, {required bool flip}) {
      Offset at(double dx, double rise) => Offset(flip ? size.width - dx : dx, top - rise * up);
      final rising = x - _foot, slope = at(rising + 9, 9 * _slope), side = Offset(flip ? size.width : 0, top + _corner);
      final points = [
        // Beside the round corner there is no room for a level part: the corner itself leans into the roof.
        if (rising - 11 < _corner) (at(0, -rising * _slope), slope) else ...[(at(0, 0), at(_corner, 0)), (at(rising - 11, 0), at(rising - 11, 0)), (at(rising, 0), slope)],
        (at(x - _ridge, _rise - _ridge * _slope / 2), at(x - _ridge, _rise - _ridge * _slope / 2)),
      ];
      if (!flip) {
        path.lineTo(side.dx, side.dy);
        for (final (turn, to) in points) {
          path.quadraticBezierTo(turn.dx, turn.dy, to.dx, to.dy);
        }
        return;
      }
      final ends = [side, for (final (_, to) in points) to];
      final (_, ridge) = points.last;
      final peak = at(x, _rise + _ridge * _slope / 2);
      path.quadraticBezierTo(peak.dx, peak.dy, ridge.dx, ridge.dy);
      for (var i = points.length - 1; i >= 0; i--) {
        path.quadraticBezierTo(points[i].$1.dx, points[i].$1.dy, ends[i].dx, ends[i].dy);
      }
    }

    final outline = Path()..moveTo(0, size.height + 2);
    half(outline, x, flip: false);
    half(outline, size.width - x, flip: true);
    outline
      ..lineTo(size.width, size.height + 2)
      ..close();
    canvas
      ..drawPath(outline.shift(const Offset(0, -2)), Paint()..color = shadow..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9))
      ..drawPath(outline, Paint()..color = bar)
      ..drawPath(outline, Paint()..color = edge..style = PaintingStyle.stroke..strokeWidth = 1);

    // Sinking, it goes down behind the bar's face: only what is above the floor shows.
    final down = (1 - up) * 30;
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(x - 60, -20, x + 60, floor));
    final small = 0.82 + 0.18 * up.clamp(0.0, 1.1);
    canvas
      ..translate(x, floor + down)
      ..scale(small);
    final walls = _soft([
      (const Offset(0, -44.5), 6),
      (const Offset(21, -44.5 + 21 * _slope), 6),
      (const Offset(21, 0), 10),
      (const Offset(-21, 0), 10),
      (const Offset(-21, -44.5 + 21 * _slope), 6),
    ]);
    canvas
      ..drawPath(walls, Paint()..color = house)
      ..drawPath(
        Path()
          ..moveTo(-24, -44.5 + 24 * _slope)
          ..lineTo(-5, -44.5 + 5 * _slope)
          ..quadraticBezierTo(0, -44.5, 5, -44.5 + 5 * _slope)
          ..lineTo(24, -44.5 + 24 * _slope),
        Paint()
          ..color = roof
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Ground old) => old.x != x || old.up != up || old.bar != bar || old.edge != edge || old.house != house;
}
