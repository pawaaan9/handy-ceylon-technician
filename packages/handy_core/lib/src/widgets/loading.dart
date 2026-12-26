import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../base/api.dart';
import '../base/app.dart';
import '../base/catalogue.dart';
import '../base/json.dart';
import '../base/theme.dart';
import 'basics.dart';
import 'pages.dart';

/// Reads again when something changed: at once if the screen is on view, otherwise when it is shown next.
mixin Refreshing<T extends StatefulWidget> on State<T> {
  HandyApp? _app;
  bool _stale = false;
  bool _onView = false;

  Future<void> refresh();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = context.app;
    if (app != _app) {
      _app?.news.removeListener(_changed);
      _app = app..news.addListener(_changed);
    }
    _onView = TickerMode.of(context) && (ModalRoute.of(context)?.isCurrent ?? true);
    if (_onView && _stale) _changed();
  }

  void _changed() {
    _stale = !_onView;
    if (_onView) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? refresh() : null);
  }

  @override
  void dispose() {
    _app?.news.removeListener(_changed);
    super.dispose();
  }
}

/// Reads one of the website's screens and shows it; keeps showing it while reading again.
class Loaded extends StatefulWidget {
  const Loaded({super.key, required this.screen, this.params = const {}, required this.builder, this.waiting, this.frame});
  final String screen;
  final Map<String, Object?> params;
  final Widget Function(BuildContext context, dynamic data, Future<void> Function() refresh) builder;

  /// Shown while waiting for the first answer.
  final Widget? waiting;

  /// Puts the waiting and "something went wrong" states in a page of their own.
  final Widget Function(BuildContext context, Widget state)? frame;

  @override
  State<Loaded> createState() => _LoadedState();
}

class _LoadedState extends State<Loaded> with Refreshing {
  Answer? _shown;
  Answer? _failure;
  int _asked = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked == 0) refresh();
  }

  @override
  void didUpdateWidget(Loaded old) {
    super.didUpdateWidget(old);
    if (old.screen != widget.screen || '${old.params}' != '${widget.params}') {
      _shown = null;
      refresh();
    }
  }

  @override
  Future<void> refresh() async {
    final turn = ++_asked;
    final answer = await context.appNow.api.see(widget.screen, widget.params);
    if (!mounted || turn != _asked) return;
    setState(() {
      if (answer.ok) {
        _shown = answer;
        _failure = null;
      } else {
        _failure = answer;
        // What is on screen stays, unless it isn't this person's to see any more.
        if (const {'not_found', 'wrong_role', 'signed_out'}.contains(answer.code)) _shown = null;
      }
    });
    if (_shown != null && _failure != null) say(context, _failure!.error ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final frame = widget.frame ?? (_, state) => state;
    if (_shown != null) return widget.builder(context, _shown!.data, refresh);
    if (_failure != null) {
      return frame(
        context,
        Problem(message: _failure!.error ?? '', missing: _failure!.code == 'not_found', onRetry: () {
          setState(() => _failure = null);
          refresh();
        }),
      );
    }
    return frame(context, widget.waiting ?? const Waiting());
  }
}

/// For screens that need the list of services: waits for it the first time.
class WithCatalogue extends StatefulWidget {
  const WithCatalogue({super.key, required this.builder, this.waiting});
  final Widget Function(BuildContext context, Catalogue catalogue) builder;
  final Widget? waiting;
  @override
  State<WithCatalogue> createState() => _WithCatalogueState();
}

class _WithCatalogueState extends State<WithCatalogue> {
  Answer? _failure;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_asked) _read();
  }

  Future<void> _read() async {
    _asked = true;
    final answer = await context.appNow.readCatalogue();
    if (mounted) setState(() => _failure = answer.ok ? null : answer);
  }

  @override
  Widget build(BuildContext context) {
    final catalogue = context.appNow.catalogue;
    if (catalogue != null) return widget.builder(context, catalogue);
    if (_failure == null) return widget.waiting ?? const Waiting();
    return Problem(message: _failure!.error ?? '', onRetry: () {
      setState(() => _failure = null);
      _read();
    });
  }
}

/// Something couldn't be shown, and a way to try again.
class Problem extends StatelessWidget {
  const Problem({super.key, required this.message, required this.onRetry, this.missing = false});
  final String message;
  final bool missing;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: missing ? LucideIcons.searchX : LucideIcons.cloudOff,
            title: missing ? message : context.t("This didn't load"),
            body: missing ? null : message,
            action: missing ? null : context.t('Try again'),
            onAction: onRetry,
          ),
        ),
      );
}

/// Grey shapes where the page will be.
class Waiting extends StatefulWidget {
  const Waiting({super.key, this.rows = 4, this.padding = const EdgeInsets.all(20)});
  final int rows;
  final EdgeInsets padding;
  @override
  State<Waiting> createState() => _WaitingState();
}

class _WaitingState extends State<Waiting> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900), lowerBound: 0.45);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 0.8;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: context.t('Loading'),
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: widget.padding,
          child: Centered(
            child: FadeTransition(
              opacity: _pulse,
              child: Column(children: [
                for (var i = 0; i < widget.rows; i++)
                  Container(margin: const EdgeInsets.only(bottom: 12), height: i == 0 ? 120 : 84, decoration: BoxDecoration(color: context.c.muted, borderRadius: BorderRadius.circular(Corners.large))),
              ]),
            ),
          ),
        ),
      );
}

/// A long list, read a page at a time.
class PagedList extends StatefulWidget {
  const PagedList({super.key, required this.screen, this.params = const {}, this.pageIn, required this.item, required this.empty, this.header, this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 32), this.separator = 12});
  final String screen;
  final Map<String, Object?> params;

  /// Where the page is inside the answer, when it isn't the answer itself.
  final String? pageIn;
  final Widget Function(BuildContext context, Json item) item;
  final Widget empty;

  /// Above the list, from the first answer.
  final Widget Function(BuildContext context, Json answer)? header;
  final EdgeInsets padding;
  final double separator;

  @override
  State<PagedList> createState() => _PagedListState();
}

class _PagedListState extends State<PagedList> with Refreshing {
  List<Json>? _items;
  Json _first = const {};
  String? _after;
  Answer? _failure;
  bool _more = false;
  int _asked = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked == 0) refresh();
  }

  @override
  void didUpdateWidget(PagedList old) {
    super.didUpdateWidget(old);
    if (old.screen != widget.screen || '${old.params}' != '${widget.params}') {
      _items = null;
      refresh();
    }
  }

  @override
  Future<void> refresh() => _read(null);

  Future<void> _read(String? after) async {
    final turn = ++_asked;
    if (after != null) setState(() => _more = true);
    final answer = await context.appNow.api.see(widget.screen, {...widget.params, 'after': after});
    if (!mounted || turn != _asked) return;
    setState(() {
      _more = false;
      if (!answer.ok) {
        _failure = answer;
        return;
      }
      _failure = null;
      final page = widget.pageIn == null ? answer.json : answer.json.child(widget.pageIn!) ?? const {};
      if (after == null) _first = answer.json;
      final known = {if (after != null) for (final i in _items ?? const <Json>[]) i['id'] ?? i['bookingId']};
      _items = [if (after != null) ...?_items, for (final i in page.list('items')) if (!known.contains(i['id'] ?? i['bookingId'])) i];
      _after = page.maybe('nextAfter');
    });
    if (_failure != null && _items != null) say(context, _failure!.error ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (items == null) {
      return _failure == null
          ? Waiting(padding: widget.padding)
          : Problem(message: _failure!.error ?? '', onRetry: () {
              setState(() => _failure = null);
              refresh();
            });
    }
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding,
        itemCount: items.length + 2,
        itemBuilder: (context, i) {
          if (i == 0) return Centered(child: SizedBox(width: double.infinity, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (widget.header != null) widget.header!(context, _first), if (items.isEmpty) widget.empty])));
          if (i <= items.length) return Centered(child: Padding(padding: EdgeInsets.only(bottom: widget.separator), child: SizedBox(width: double.infinity, child: widget.item(context, items[i - 1]))));
          if (_after == null) return const SizedBox.shrink();
          return Centered(child: HandyButton(context.t('Show more'), look: Look.outline, busy: _more, onPressed: () => _read(_after)));
        },
      ),
    );
  }
}
