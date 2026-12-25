import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../base/app.dart';
import '../base/theme.dart';
import 'basics.dart';

/// Reading width on tablets: the page stays centred.
const maxPageWidth = 640.0;

class Centered extends StatelessWidget {
  const Centered({super.key, required this.child, this.width = maxPageWidth});
  final Widget child;
  final double width;
  @override
  Widget build(BuildContext context) => Align(alignment: Alignment.topCenter, heightFactor: 1, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: width), child: child));
}

/// Pages behind the main ones: back, a centred title with a line under it, and room for one main button at the bottom.
class SubPage extends StatelessWidget {
  const SubPage({super.key, required this.title, this.subtitle, required this.body, this.bottom, this.actions = const [], this.close = false, this.onBack});
  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? bottom;
  final List<Widget> actions;

  /// An X instead of an arrow, for something the person is in the middle of.
  final bool close;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: statusBar(onColour: false, dark: context.isDark),
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 60,
          backgroundColor: c.background,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          centerTitle: true,
          automaticallyImplyLeading: false,
          leading: Navigator.of(context).canPop() || onBack != null
              ? RoundButton(close ? LucideIcons.x : LucideIcons.chevronLeft, label: context.t(close ? 'Close' : 'Back'), onPressed: onBack ?? () => Navigator.of(context).maybePop())
              : null,
          title: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: context.text.titleMedium!.copyWith(fontSize: 16.5), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (subtitle != null) Text(subtitle!, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
          actions: [...actions, const SizedBox(width: 6)],
          shape: Border(bottom: BorderSide(color: c.border)),
        ),
        body: body,
        bottomNavigationBar: bottom,
      ),
    );
  }
}

/// The bar at the bottom of a page with its main button, and what it will do or cost on the left.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.child, this.label, this.value});
  final Widget child;
  final String? label, value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      // Above the keyboard, so the button can always be reached.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.card, border: Border(top: BorderSide(color: c.border))),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Centered(
              child: Row(children: [
                if (value != null) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 170),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (label != null) Text(label!, style: context.text.bodySmall, maxLines: 2),
                      Text(value!, style: context.text.titleLarge),
                    ]),
                  ),
                  const SizedBox(width: 16),
                ],
                Expanded(child: child),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The main pages: a full-colour top, and a sheet with one big round corner that scrolls over it.
class BrandPage extends StatefulWidget {
  const BrandPage({super.key, required this.top, required this.children, this.onRefresh, this.backdrop, this.controller, this.sheetPadding = const EdgeInsets.fromLTRB(20, 26, 20, 32), this.navigator});
  final Widget top;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  /// Drawn behind the top.
  final Widget? backdrop;
  final ScrollController? controller;
  final EdgeInsets sheetPadding;
  final Widget? navigator;

  @override
  State<BrandPage> createState() => _BrandPageState();
}

class _BrandPageState extends State<BrandPage> {
  bool _moved = false;

  bool _onScroll(ScrollNotification n) {
    final moved = n.depth == 0 && n.metrics.axis == Axis.vertical && n.metrics.pixels > 4;
    if (n.depth == 0 && moved != _moved) setState(() => _moved = moved);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final scroll = CustomScrollView(
      controller: widget.controller,
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(child: SafeArea(bottom: false, child: Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 22), child: Centered(child: SizedBox(width: double.infinity, child: widget.top))))),
        SliverLayoutBuilder(
          // At least down to the bottom of the screen, however little there is on it.
          builder: (context, space) => SliverToBoxAdapter(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: math.max(0, space.viewportMainAxisExtent - space.precedingScrollExtent)),
              child: DecoratedBox(
                decoration: BoxDecoration(color: c.background, borderRadius: const BorderRadius.only(topLeft: Radius.circular(Corners.sheet))),
                child: Padding(
                  padding: widget.sheetPadding,
                  child: Centered(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: statusBar(onColour: true, dark: context.isDark),
      child: Scaffold(
        backgroundColor: c.background,
        bottomNavigationBar: widget.navigator,
        body: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: Stack(children: [
          // The colour stops halfway, so pulling the sheet up past its end never shows it underneath.
          Positioned(left: 0, right: 0, top: 0, height: MediaQuery.sizeOf(context).height * 0.6, child: ColoredBox(color: c.brand)),
          if (widget.backdrop != null) Positioned(left: 0, right: 0, top: 0, child: widget.backdrop!),
          Positioned.fill(child: widget.onRefresh == null ? scroll : RefreshIndicator(onRefresh: widget.onRefresh!, edgeOffset: MediaQuery.paddingOf(context).top, child: scroll)),
          // The clock and battery stay readable when the sheet has moved up under them.
          if (_moved) Positioned(left: 0, right: 0, top: 0, height: MediaQuery.paddingOf(context).top, child: ColoredBox(color: c.brand)),
        ]),
        ),
      ),
    );
  }
}

/// The same look for long lists: the coloured top stays and the list scrolls in the sheet.
class SheetPage extends StatelessWidget {
  const SheetPage({super.key, required this.top, required this.body, this.backdrop, this.bottom, this.navigator, this.topPadding = const EdgeInsets.fromLTRB(20, 10, 20, 20)});
  final Widget top, body;
  final Widget? backdrop, bottom, navigator;
  final EdgeInsets topPadding;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: statusBar(onColour: true, dark: context.isDark),
      child: Scaffold(
        backgroundColor: c.brand,
        bottomNavigationBar: bottom ?? navigator,
        body: Stack(children: [
          if (backdrop != null) Positioned(left: 0, right: 0, top: 0, child: backdrop!),
          Column(children: [
            SafeArea(bottom: false, child: Padding(padding: topPadding, child: Centered(child: SizedBox(width: double.infinity, child: top)))),
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.only(topLeft: Radius.circular(Corners.sheet)),
                child: ColoredBox(color: c.background, child: SizedBox(width: double.infinity, child: body)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Two or three views of the same page, on the coloured top.
class Segments extends StatelessWidget {
  const Segments({super.key, required this.labels, required this.current, required this.onTap});
  final List<String> labels;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == current,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    constraints: const BoxConstraints(minHeight: 42),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: i == current ? 1 : 0), borderRadius: BorderRadius.circular(14)),
                    child: Text(label, textAlign: TextAlign.center, style: context.text.titleSmall!.copyWith(color: i == current ? HandyColors.light.brand : Colors.white)),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// Faint streets behind a coloured top. A pattern only: it shows no real place and nobody's position.
class Streets extends StatelessWidget {
  const Streets({super.key, this.height = 260});
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: SizedBox(height: height, width: double.infinity, child: ClipRect(child: CustomPaint(painter: _StreetLines(context.c.brandLine)))));
}

class _StreetLines extends CustomPainter {
  const _StreetLines(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    Paint line(double width) => Paint()
      ..color = color.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final w = size.width, h = size.height;
    canvas
      ..drawPath(Path()..moveTo(-20, h * 0.78)..quadraticBezierTo(w * 0.35, h * 0.5, w * 0.55, h * 0.62)..quadraticBezierTo(w * 0.8, h * 0.78, w + 20, h * 0.42), line(13))
      ..drawPath(Path()..moveTo(w * 0.18, -10)..quadraticBezierTo(w * 0.26, h * 0.5, w * 0.12, h + 10), line(9))
      ..drawPath(Path()..moveTo(w * 0.7, -10)..quadraticBezierTo(w * 0.62, h * 0.4, w * 0.78, h + 10), line(9));
    final small = line(4);
    for (var i = 0; i < 6; i++) {
      final y = h * (0.12 + i * 0.16);
      canvas.drawLine(Offset(-10, y + 18), Offset(w + 10, y - 22), small);
    }
    for (var i = 0; i < 5; i++) {
      final x = w * (0.05 + i * 0.235);
      canvas.drawLine(Offset(x, -10), Offset(x + 26, h + 10), small);
    }
  }

  @override
  bool shouldRepaint(_StreetLines old) => old.color != color;
}

/// "What needs fixing today?", its last words in the second colour.
class Headline extends StatelessWidget {
  const Headline(this.start, this.end, {super.key, this.size = 27, this.breakLine = false});
  final String start, end;
  final double size;
  final bool breakLine;

  @override
  Widget build(BuildContext context) {
    final style = context.text.headlineMedium!.copyWith(color: Colors.white, fontSize: size, height: 1.25);
    return Semantics(
      header: true,
      child: Text.rich(TextSpan(text: '$start${breakLine ? '\n' : ' '}', children: [TextSpan(text: end, style: TextStyle(color: context.c.highlight))]), style: style),
    );
  }
}

typedef TabItem = ({IconData icon, String label, int badge});

/// Home, Requests, Messages, Account: a pill marks the one that's open.
class TabsBar extends StatelessWidget {
  const TabsBar({super.key, required this.items, required this.current, required this.onTap});
  final List<TabItem> items;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.card, border: Border(top: BorderSide(color: c.border))),
      child: SafeArea(
        top: false,
        child: Centered(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, item) in items.indexed)
                  Expanded(
                    child: Semantics(
                      selected: i == current,
                      button: true,
                      label: item.badge > 0 ? '${item.label}, ${context.tn(item.badge, '{n} new', '{n} new')}' : item.label,
                      excludeSemantics: true,
                      child: InkResponse(
                        onTap: () => onTap(i),
                        radius: 44,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                            width: i == current ? 60 : 44,
                            height: 32,
                            decoration: BoxDecoration(color: i == current ? c.accent : c.accent.withValues(alpha: 0), borderRadius: BorderRadius.circular(16)),
                            child: Center(
                              child: Badge(
                                isLabelVisible: item.badge > 0,
                                label: Text(item.badge > 99 ? '99+' : '${item.badge}'),
                                backgroundColor: c.urgent,
                                textColor: c.onUrgent,
                                child: Icon(item.icon, size: 21, color: i == current ? toneOf(context, Tone.brand).text : c.mutedForeground),
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          // Always whole: a long word in Sinhala or Tamil gets smaller instead of breaking.
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                item.label,
                                maxLines: 1,
                                style: context.text.labelSmall!.copyWith(height: 1.2, color: i == current ? toneOf(context, Tone.brand).text : c.mutedForeground),
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The tabs' pages. Each is built when first opened and keeps its place; only the open one refreshes itself.
class TabPages extends StatefulWidget {
  const TabPages({super.key, required this.current, required this.pages});
  final int current;
  final List<WidgetBuilder> pages;
  @override
  State<TabPages> createState() => _TabPagesState();
}

class _TabPagesState extends State<TabPages> {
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

/// Opens a page on top of this one.
Future<T?> open<T>(BuildContext context, Widget page, {bool modal = false}) => Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page, fullscreenDialog: modal));

/// Nothing here yet, and what to do about it.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.body, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? body, action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Column(children: [
          Container(width: 76, height: 76, decoration: BoxDecoration(color: context.c.accent, shape: BoxShape.circle), child: Icon(icon, size: 32, color: toneOf(context, Tone.brand).text)),
          gap16,
          Text(title, style: context.text.titleLarge, textAlign: TextAlign.center),
          if (body != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(body!, style: context.text.bodyMedium!.copyWith(color: context.c.mutedForeground), textAlign: TextAlign.center)),
          if (action != null) Padding(padding: const EdgeInsets.only(top: 18), child: HandyButton(action!, onPressed: onAction, expand: false)),
        ]),
      );
}
