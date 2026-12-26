import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../base/app.dart';
import '../base/format.dart';
import '../base/json.dart';
import '../base/labels.dart';
import '../base/outbox.dart';
import '../base/theme.dart';
import '../base/translator.dart';
import '../widgets/ask.dart';
import '../widgets/basics.dart';
import '../widgets/fields.dart';
import '../widgets/loading.dart';
import '../widgets/media.dart';
import '../widgets/pages.dart';

/// The tab with every conversation about a request or a job, latest first.
class ChatsPage extends StatelessWidget {
  const ChatsPage({super.key, required this.empty});
  final String empty;

  @override
  Widget build(BuildContext context) {
    Widget list(List<Widget> children) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 32),
          children: [Centered(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))],
        );
    return SheetPage(
      top: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(context.t('Messages'), style: context.text.headlineMedium!.copyWith(color: Colors.white))),
      body: Loaded(
        screen: 'conversations',
        waiting: const Waiting(padding: EdgeInsets.zero),
        frame: (_, state) => list([state]),
        builder: (context, data, refresh) {
          final all = listOf(data);
          return RefreshIndicator(
            onRefresh: refresh,
            child: list([
              if (all.isEmpty) EmptyState(icon: LucideIcons.messagesSquare, title: context.t('No messages yet'), body: empty),
              for (final chat in all) Padding(padding: const EdgeInsets.only(bottom: 12), child: _row(context, chat)),
            ]),
          );
        },
      ),
    );
  }

  /// The time today, then "Yesterday", then the day.
  static String _when(DateTime at, Translator t) {
    final day = colomboToday(at), today = colomboToday();
    if (day == today) return formatTime(at, t.lang);
    if (day == addDays(today, -1)) return t('Yesterday');
    return day.substring(0, 4) == today.substring(0, 4) ? formatShortDay(day, t.lang) : formatDay(day, t.lang);
  }

  Widget _row(BuildContext context, Json chat) {
    final app = context.app, c = context.c;
    // Technicians aren't told customers' names in messages, so for them the job comes first.
    final known = chat.child('other')?.maybe('name'), job = chat.str('title');
    final name = known ?? (app.isCustomer ? context.t('The technician') : job);
    final count = app.unreadIn(chat.str('id')), unread = app.notices == null ? chat.flag('unread') : count > 0;
    // The website's words for a message without any, in English; anything else is what the person wrote.
    final preview = chat.maybe('preview'), files = preview != null && RegExp(r'^Sent (a file|\d+ files)$').hasMatch(preview);
    return Panel(
      onTap: () => open(context, ChatScreen(id: chat.str('id'))),
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Avatar(name: known ?? '', photo: chat.child('other')?.maybe('photoURL'), size: 50),
        const SizedBox(width: 13),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(name, style: context.text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (chat.time('at') != null) Padding(padding: const EdgeInsets.only(left: 10), child: Text(_when(chat.time('at')!, app.t), style: context.text.bodySmall!.copyWith(fontSize: 11.5))),
            ]),
            if (name != job) Text(job, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 3),
            Row(children: [
              Expanded(
                child: Text(
                  preview == null ? context.t('Attached files') : files ? app.t.message(preview) : preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium!.copyWith(color: unread ? c.foreground : c.mutedForeground, fontWeight: unread ? FontWeight.w600 : null),
                ),
              ),
              if (unread)
                Semantics(
                  label: count > 0 ? context.tn(count, '{n} new', '{n} new') : context.t('Unread'),
                  excludeSemantics: true,
                  child: Container(
                    margin: const EdgeInsets.only(left: 8),
                    constraints: BoxConstraints(minWidth: count > 0 ? 21 : 10, minHeight: count > 0 ? 21 : 10),
                    padding: EdgeInsets.symmetric(horizontal: count > 0 ? 6 : 0),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.urgent, borderRadius: BorderRadius.circular(11)),
                    child: count > 0 ? Text(count > 99 ? '99+' : '$count', style: context.text.labelSmall!.copyWith(color: c.onUrgent, height: 1)) : null,
                  ),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// One conversation. New messages appear by themselves, being on screen marks them read, and what is written shows at once.
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => Loaded(
        screen: 'conversation',
        params: {'id': id},
        frame: (context, state) => SubPage(title: context.t('Messages'), body: state),
        builder: (context, data, refresh) => _Chat(chat: (data as Map).cast<String, dynamic>(), refresh: refresh),
      );
}

class _Chat extends StatefulWidget {
  const _Chat({required this.chat, required this.refresh});
  final Json chat;
  final Future<void> Function() refresh;
  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> with WidgetsBindingObserver {
  late final HandyApp _app = context.appNow;
  late final Outbox _outbox = _app.outbox;
  late final String _id = widget.chat.str('id');
  late Json _chat = widget.chat;
  late final _text = TextEditingController(text: _outbox.drafts[_id]);
  final _scroll = ScrollController();
  String _key = newKey();
  late final _files = Uploads(backend: _app.backend, folder: () => 'messageDrafts/${_app.backend.uid}/$_key', max: 3);

  final Map<String, Json> _messages = {};

  /// Files sent from this phone, by message: they show at once, without fetching them back.
  final Map<String, List<File>> _own = {};

  /// When a message came on screen, for those that came while looking.
  final Map<String, DateTime> _born = {};

  StreamSubscription<List<Json>>? _live;
  bool _isLive = false;
  Timer? _again, _check;
  int _misses = 0;

  static const _page = 50, _firstRead = 100;
  int _limit = _page;
  bool _hasOlder = false, _asking = false;

  bool _onView = false, _awake = true, _unseen = false, _refused = false;

  /// Scrolled up to older messages, and how many have come below since.
  bool _away = false;
  int _below = 0;

  /// Something was said, so the lists behind this page are out of date.
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _take(_chat.list('messages'), first: true);
    _hasOlder = _messages.length >= _firstRead;
    _unseen = _chat.flag('unread') || _app.hasUnread(_id);
    _outbox.arrived(_id, _messages.containsKey);
    _keepFiles();
    _outbox
      ..addListener(_sending)
      ..wake();
    _text.addListener(() => _text.text.isEmpty ? _outbox.drafts.remove(_id) : _outbox.drafts[_id] = _text.text);
    _scroll.addListener(_scrolled);
    _listen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final onView = ModalRoute.of(context)?.isCurrent ?? true;
    if (onView == _onView) return;
    _onView = onView;
    if (onView) {
      _app.watching = _id;
      _look();
    } else if (_app.watching == _id) {
      _app.watching = null;
    }
  }

  @override
  void didUpdateWidget(_Chat old) {
    super.didUpdateWidget(old);
    if (old.chat == widget.chat) return;
    _chat = widget.chat;
    _arrived(_chat.list('messages'));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _awake = true;
      _listen();
      _outbox.wake();
      _look();
    } else if (state == AppLifecycleState.paused) {
      _awake = false;
      _again?.cancel();
      _live?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _outbox.removeListener(_sending);
    _live?.cancel();
    _again?.cancel();
    _check?.cancel();
    if (_app.watching == _id) _app.watching = null;
    if (_changed) scheduleMicrotask(_app.changed);
    _text.dispose();
    _scroll.dispose();
    _files.dispose();
    super.dispose();
  }

  // ── Hearing ─────────────────────────────────────────────────────────────

  /// Keeps these messages. True when the other person has said something new.
  bool _take(List<Json> list, {bool first = false}) {
    final newest = _messages.values.fold('', (last, m) => m.str('at').compareTo(last) > 0 ? m.str('at') : last);
    var news = false;
    for (final m in list) {
      final id = m.str('id');
      if (!first && !_messages.containsKey(id) && m.str('at').compareTo(newest) > 0) {
        _born.putIfAbsent(id, DateTime.now);
        _changed = true;
        if (!m.flag('mine')) {
          news = true;
          if (_away) _below++;
        }
      }
      _messages[id] = m;
    }
    return news;
  }

  void _arrived(List<Json> list) {
    final news = _take(list);
    _outbox.arrived(_id, _messages.containsKey);
    if (!news) return;
    _unseen = true;
    _look();
  }

  void _listen() {
    _again?.cancel();
    _live?.cancel();
    final limit = _limit;
    _live = _app.backend.messages(_id, limit: limit).listen((list) {
      if (!mounted) return;
      final back = !_isLive;
      setState(() {
        _misses = 0;
        _isLive = true;
        if (limit > _page) _hasOlder = list.length >= limit;
        _asking = false;
        _arrived(list);
      });
      if (back) _outbox.wake();
    }, onError: (Object e) {
      debugPrint('[messages] live updates stopped: $e');
      if (!mounted) return;
      _isLive = _asking = false;
      // A stream that failed stays silent. Until a new one works, the website is asked.
      _again = Timer(Duration(seconds: const [2, 5, 10, 15][math.min(_misses++, 3)]), () {
        _listen();
        unawaited(_read());
      });
    });
  }

  Future<void> _read() async {
    final accepted = {for (final m in _outbox.of(_id)) if (m.way == Way.accepted) m.id};
    final answer = await _app.api.see('conversation', {'id': _id});
    if (!mounted || !answer.ok) return;
    setState(() {
      _chat = answer.json;
      _arrived(_chat.list('messages'));
    });
    _outbox.arrived(_id, accepted.contains);
  }

  /// Marks the conversation read, once the person is really looking at it.
  void _look() {
    if (!_unseen || !_onView || !_awake) return;
    _unseen = false;
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_app.readChat(_id)));
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _older() {
    if (!_hasOlder || _asking || !_isLive) return;
    _asking = true;
    _limit = _messages.length + _page;
    _listen();
  }

  void _scrolled() {
    final at = _scroll.position;
    if (at.pixels > at.maxScrollExtent - 500) _older();
    final away = at.pixels > 260;
    if (away == _away) return;
    setState(() {
      _away = away;
      if (!away) _below = 0;
    });
  }

  void _toLatest() {
    if (!_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context) || _scroll.offset > 4000) return _scroll.jumpTo(0);
    unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 280), curve: Curves.easeOut));
  }

  // ── Saying ──────────────────────────────────────────────────────────────

  void _send() {
    if (_files.busy) return say(context, _app.t('Wait for your files to finish uploading.'));
    if (_files.failed) return say(context, _app.t("Some files didn't upload. Try them again or remove them."));
    final body = _text.text.trim(), sent = _files.values;
    if (body.isEmpty && sent.isEmpty) return;
    _outbox.send(chat: _id, key: _key, body: body, files: [for (final (i, f) in _files.items.indexed) (file: f.file, sent: sent[i])]);
    _changed = true;
    _key = newKey();
    _text.clear();
    _files.clear();
    _toLatest();
  }

  void _keepFiles() {
    for (final m in _outbox.of(_id)) {
      if (m.files.isNotEmpty) _own[m.id] = [for (final f in m.files) f.file];
    }
  }

  /// Something happened to a message on its way.
  void _sending() {
    if (!mounted) return;
    final all = _outbox.of(_id);
    for (final m in all) {
      _born.putIfAbsent(m.id, DateTime.now);
    }
    _keepFiles();
    setState(() {});
    // Taken by the website, but not seen here: the live updates have a moment, then the website is asked.
    if (all.any((m) => m.way == Way.accepted)) {
      _check ??= Timer(Duration(seconds: _isLive ? 4 : 0), () {
        _check = null;
        if (_outbox.of(_id).any((m) => m.way == Way.accepted)) unawaited(_read());
      });
    }
    // Turned away: perhaps the conversation was closed meanwhile.
    final refused = all.any((m) => m.refused);
    if (refused && !_refused) unawaited(_read());
    _refused = refused;
  }

  // ── Showing ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final other = _chat.child('other');
    final name = other?.maybe('name') ?? context.t(_app.isCustomer ? 'The technician' : 'The customer');
    final posting = _chat.child('posting') ?? const {};
    // Newest first, and before them what is still on its way.
    final shown = <({Json message, Outgoing? out})>[
      for (final m in _outbox.of(_id).reversed)
        if (!_messages.containsKey(m.id)) (message: {'id': m.id, 'mine': true, 'body': m.body, 'at': m.at.toUtc().toIso8601String(), 'attachments': [for (final f in m.files) f.sent]}, out: m),
      for (final m in _messages.values.toList()..sort((a, b) => b.str('at').compareTo(a.str('at')))) (message: m, out: null),
    ];
    return SubPage(
      title: name,
      subtitle: _chat.maybe('title'),
      face: Avatar(name: other?.maybe('name') ?? '', photo: other?.maybe('photoURL'), size: 38),
      actions: [RoundButton(LucideIcons.ellipsisVertical, label: context.t('More'), onPressed: () => _more(name))],
      body: Column(children: [
        Expanded(
          child: shown.isEmpty
              ? Center(child: SingleChildScrollView(child: EmptyState(icon: LucideIcons.messageCircle, title: context.t('No messages yet'), body: context.t('Use messages to agree details about the job\'s scope and timing.'))))
              : Stack(children: [
                  Positioned.fill(
                    child: ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      itemCount: shown.length,
                      // Each message keeps its place on screen, and its pictures, when others come after it.
                      findChildIndexCallback: (key) {
                        final i = shown.indexWhere((s) => s.message.str('id') == (key as ValueKey<String>).value);
                        return i < 0 ? null : i;
                      },
                      itemBuilder: (context, i) => _item(context, shown, i, name),
                    ),
                  ),
                  PositionedDirectional(end: 14, bottom: 12, child: _latest(context)),
                ]),
        ),
        if (posting.flag('canPost'))
          DecoratedBox(
            decoration: BoxDecoration(color: c.card, border: Border(top: BorderSide(color: c.border))),
            child: SafeArea(top: false, minimum: const EdgeInsets.only(bottom: 8), child: Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: Centered(child: _writer(context)))),
          )
        else
          SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: Centered(child: Note(posting.str('reason'))))),
      ]),
    );
  }

  Widget _item(BuildContext context, List<({Json message, Outgoing? out})> shown, int i, String name) {
    final (:message, :out) = shown[i];
    DateTime at(int i) => shown[i].message.time('at')!;
    final day = colomboToday(at(i));
    final first = i == shown.length - 1 || colomboToday(at(i + 1)) != day;
    // Said in one go by the same person: closer together, with one time under them.
    bool together(int newer) =>
        shown[newer].message.flag('mine') == shown[newer + 1].message.flag('mine') && colomboToday(at(newer)) == colomboToday(at(newer + 1)) && at(newer).difference(at(newer + 1)).inMinutes.abs() < 5;
    final after = i < shown.length - 1 && !first && together(i), before = i > 0 && together(i - 1) && out?.way != Way.stuck;
    final today = colomboToday();
    final id = message.str('id');
    return Centered(
      key: ValueKey(id),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (first)
          Center(
            child: Container(
              margin: const EdgeInsets.fromLTRB(0, 10, 0, 14),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
              decoration: BoxDecoration(color: context.c.muted, borderRadius: BorderRadius.circular(14)),
              child: Text(day == today ? context.t('Today') : day == addDays(today, -1) ? context.t('Yesterday') : formatDay(day, _app.lang), style: context.text.labelSmall!.copyWith(color: context.c.mutedForeground)),
            ),
          ),
        _Entrance(
          on: _born[id] != null && DateTime.now().difference(_born[id]!).inMilliseconds < 500,
          right: message.flag('mine'),
          child: _Bubble(message: message, out: out, name: name, after: after, before: before, own: _own[id] ?? const []),
        ),
        if (out?.way == Way.stuck) _stuck(context, out!),
        SizedBox(height: before ? 3 : 12),
      ]),
    );
  }

  /// Why a message didn't go, and what to do about it.
  Widget _stuck(BuildContext context, Outgoing out) {
    final c = context.c;
    Widget act(String label, VoidCallback onTap) => TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(foregroundColor: c.primary, textStyle: context.text.titleSmall, padding: const EdgeInsets.symmetric(horizontal: 10), minimumSize: const Size(44, 44)),
          child: Text(label),
        );
    return Semantics(
      liveRegion: true,
      child: Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(out.refused && out.problem!.isNotEmpty ? out.problem! : context.t('Not sent'), textAlign: TextAlign.end, style: context.text.bodySmall!.copyWith(color: c.destructive, fontWeight: FontWeight.w600)),
        ),
        act(context.t('Try again'), () => _outbox.retry(_id)),
        act(context.t('Delete'), () => _outbox.remove(out)),
      ]),
    );
  }

  /// Back to the end, with how many messages have come there meanwhile.
  Widget _latest(BuildContext context) {
    final c = context.c;
    return IgnorePointer(
      ignoring: !_away,
      child: ExcludeSemantics(
        excluding: !_away,
        child: AnimatedScale(
          scale: _away ? 1 : 0,
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
          child: Badge(
            isLabelVisible: _below > 0,
            label: Text(_below > 99 ? '99+' : '$_below'),
            backgroundColor: c.urgent,
            textColor: c.onUrgent,
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.border), boxShadow: [BoxShadow(color: c.navy.withValues(alpha: 0.16), blurRadius: 12, offset: const Offset(0, 3))]),
              child: RoundButton(LucideIcons.chevronDown, label: context.t('Latest messages'), back: c.card, front: toneOf(context, Tone.brand).text, onPressed: _toLatest),
            ),
          ),
        ),
      ),
    );
  }

  Widget _writer(BuildContext context) {
    final c = context.c;
    OutlineInputBorder edge(BorderSide side) => OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: side);
    return ListenableBuilder(
      listenable: Listenable.merge([_files, _text]),
      builder: (context, _) {
        final ready = _text.text.trim().isNotEmpty || _files.items.isNotEmpty;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_files.items.isNotEmpty || _files.problem != null) Padding(padding: const EdgeInsets.fromLTRB(6, 8, 6, 12), child: UploadTiles(uploads: _files, size: 72)),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            RoundButton(LucideIcons.paperclip, size: 48, label: context.t('Attach photos or PDFs'), front: c.mutedForeground, onPressed: _files.items.length >= _files.max ? null : () async {
              final picked = await pickFiles(context);
              if (context.mounted) await _files.add(picked, _app.t.call);
            }),
            const SizedBox(width: 4),
            Expanded(
              child: TextField(
                controller: _text,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: context.t('Write a message'),
                  counterText: '',
                  fillColor: c.muted,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  enabledBorder: edge(BorderSide.none),
                  focusedBorder: edge(BorderSide(color: c.primary)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            RoundButton(LucideIcons.sendHorizontal, size: 48, label: context.t('Send'), back: ready ? c.primary : c.muted, front: ready ? c.onPrimary : c.mutedForeground, onPressed: ready ? _send : null),
          ]),
        ]);
      },
    );
  }

  Future<void> _more(String name) async {
    final chat = _chat, t = _app.t;
    final blocked = chat.flag('blockedByMe');
    final link = chat.maybe('bookingId') != null ? '/${_app.isCustomer ? 'customer/bookings' : 'technician/jobs'}/${chat.str('bookingId')}' : '/${_app.isCustomer ? 'customer' : 'technician'}/requests/${chat.str('requestId')}';
    final picked = await pickFrom<String>(context, title: name, choices: [
      (value: 'job', label: t(chat.maybe('bookingId') != null ? 'Open the job' : 'Open the request')),
      (value: 'block', label: t(blocked ? 'Unblock messages' : 'Block messages')),
      if (!chat.flag('reported')) (value: 'report', label: t('Report this conversation')),
    ]);
    if (!mounted || picked == null) return;
    if (picked == 'job') return openLink(context, link);
    if (picked == 'block') {
      await ask(context,
          title: t(blocked ? 'Unblock messages' : 'Block messages'),
          intro: blocked
              ? t("You'll both be able to write to each other again.")
              : t('Stops messages both ways between you and {otherName}, on every job you share. Job steps, quotations, payments and cancelling still work.', {'otherName': name}),
          action: 'setBlock',
          values: {'conversationId': _id, 'blocked': !blocked},
          submit: t(blocked ? 'Unblock' : 'Block messages'),
          look: blocked ? Look.filled : Look.danger);
      return;
    }
    await ask(context,
        title: t('Report this conversation'),
        intro: t("Handy Ceylon staff will be able to read this conversation, and only because you report it. The other person isn't told."),
        asks: [
          Ask('reason', t("What's wrong?"), kind: AskKind.pick, choices: [for (final e in conversationReports.entries) (value: e.key, label: t(e.value))]),
          Ask('details', t('Details (optional)'), kind: AskKind.area, max: 1000),
        ],
        action: 'reportConversation',
        values: {'conversationId': _id},
        submit: t('Send report'),
        done: t("You've reported this conversation. Our team will look at it."));
  }
}

/// A new message grows out of its own corner.
class _Entrance extends StatelessWidget {
  const _Entrance({required this.on, required this.right, required this.child});
  final bool on, right;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: on && !MediaQuery.disableAnimationsOf(context) ? 0 : 1, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (_, t, child) => Opacity(opacity: t, child: Transform.scale(scale: 0.86 + 0.14 * t, alignment: right ? Alignment.bottomRight : Alignment.bottomLeft, child: child)),
        child: child,
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.out, required this.name, required this.after, required this.before, required this.own});
  final Json message;

  /// While it is on its way.
  final Outgoing? out;
  final String name;

  /// Whether it comes right after another by the same person, and right before one.
  final bool after, before;

  /// The attached files on this phone, when they were sent from it.
  final List<File> own;

  @override
  Widget build(BuildContext context) {
    final c = context.c, mine = message.flag('mine'), stuck = out?.way == Way.stuck;
    final front = stuck || !mine ? c.foreground : c.onPrimary;
    final files = message.list('attachments');
    const round = Radius.circular(20), tight = Radius.circular(6);
    final (icon, state) = out == null || out!.way == Way.accepted ? (LucideIcons.check, context.t('Sent#message')) : (LucideIcons.clock3, context.t('Sending'));
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Semantics(
        container: true,
        label: mine ? context.t('You') : name,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, maxPageWidth) * 0.78),
          padding: EdgeInsets.fromLTRB(14, 9, 14, before ? 9 : 8),
          decoration: BoxDecoration(
            color: stuck ? c.card : mine ? c.primary : c.muted,
            border: stuck ? Border.all(color: c.destructive) : null,
            borderRadius: mine ? BorderRadius.only(topLeft: round, bottomLeft: round, topRight: after ? tight : round, bottomRight: tight) : BorderRadius.only(topRight: round, bottomRight: round, topLeft: after ? tight : round, bottomLeft: tight),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (files.isNotEmpty) Padding(padding: EdgeInsets.only(bottom: message.str('body').isEmpty ? 2 : 7, top: 3), child: out == null ? FilesView(files, size: 120, meanwhile: own) : _onTheWay(context, files)),
            if (message.str('body').isNotEmpty) SelectionArea(child: Text(message.str('body'), style: context.text.bodyLarge!.copyWith(color: front, fontSize: 14.5, height: 1.42))),
            if (!before && !stuck)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(formatTime(message.time('at')!, context.app.lang), style: context.text.bodySmall!.copyWith(fontSize: 11, color: front.withValues(alpha: mine ? 0.8 : 0.7))),
                  if (mine) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(icon, size: 13, color: front.withValues(alpha: 0.8), semanticLabel: state)),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  /// The website has no address for these yet, so they are shown from the phone.
  Widget _onTheWay(BuildContext context, List<Json> files) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (i, f) in files.indexed)
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: f.str('contentType').startsWith('image/')
                ? Image.file(own[i], width: 120, height: 120, fit: BoxFit.cover, cacheWidth: 360, errorBuilder: (_, _, _) => ColoredBox(color: context.c.muted, child: const SizedBox.square(dimension: 120)))
                : Container(
                    color: context.c.card,
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(LucideIcons.fileText, size: 20, color: context.c.primary),
                      const SizedBox(width: 10),
                      Flexible(child: Text(f.str('name'), style: context.text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
          ),
      ]);
}

/// Opens what a notification or a message is about. Links are the website's own addresses.
Future<void> openLink(BuildContext context, String? link) async {
  final page = link == null ? null : context.appNow.pageFor?.call(link);
  if (page != null) await open(context, page);
}
