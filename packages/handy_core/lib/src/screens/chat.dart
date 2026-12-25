import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../base/app.dart';
import '../base/format.dart';
import '../base/json.dart';
import '../base/labels.dart';
import '../base/theme.dart';
import '../widgets/ask.dart';
import '../widgets/basics.dart';
import '../widgets/fields.dart';
import '../widgets/loading.dart';
import '../widgets/media.dart';
import '../widgets/pages.dart';

/// Every conversation about a request or a job, latest first.
class ChatsPage extends StatelessWidget {
  const ChatsPage({super.key, required this.empty});
  final String empty;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Loaded(
          screen: 'conversations',
          waiting: const Waiting(padding: EdgeInsets.zero),
          builder: (context, data, _) {
            final all = listOf(data);
            if (all.isEmpty) return EmptyState(icon: LucideIcons.messagesSquare, title: context.t('No messages yet'), body: empty);
            return Column(children: [for (final chat in all) Padding(padding: const EdgeInsets.only(bottom: 12), child: _row(context, chat))]);
          },
        ),
      ]);

  Widget _row(BuildContext context, Json chat) {
    final app = context.app, c = context.c;
    // Technicians aren't told customers' names in messages, so for them the job comes first.
    final known = chat.child('other')?.maybe('name'), job = chat.str('title');
    final name = known ?? (app.isCustomer ? context.t('The technician') : job);
    final unread = app.notices == null ? chat.flag('unread') : app.hasUnread(chat.str('id'));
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
              if (chat.time('at') != null) Text(formatAgo(chat.time('at')!, app.t), style: context.text.bodySmall!.copyWith(fontSize: 11.5)),
            ]),
            if (name != job) Text(job, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 3),
            Row(children: [
              Expanded(
                child: Text(
                  chat.maybe('preview') ?? context.t('Attached files'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium!.copyWith(color: unread ? c.foreground : c.mutedForeground, fontWeight: unread ? FontWeight.w600 : null),
                ),
              ),
              if (unread) Container(width: 10, height: 10, margin: const EdgeInsets.only(left: 8), decoration: BoxDecoration(color: c.urgent, shape: BoxShape.circle)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// One conversation. New messages appear by themselves, and being on screen marks them read.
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
  late final String _id = widget.chat.str('id');
  final _text = TextEditingController();
  String _key = newKey();
  late final _files = Uploads(backend: _app.backend, folder: () => 'messageDrafts/${_app.backend.uid}/$_key', max: 3);
  StreamSubscription<List<Json>>? _live;
  final Map<String, Json> _messages = {};
  bool _busy = false, _isLive = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _take(widget.chat.list('messages'));
    _app.watching = _id;
    _listen();
    if (widget.chat.flag('unread')) _seen();
  }

  @override
  void didUpdateWidget(_Chat old) {
    super.didUpdateWidget(old);
    _take(widget.chat.list('messages'));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _listen();
      _seen();
    } else if (state == AppLifecycleState.paused) {
      _live?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _live?.cancel();
    if (_app.watching == _id) _app.watching = null;
    _text.dispose();
    _files.dispose();
    super.dispose();
  }

  void _take(List<Json> list) {
    for (final m in list) {
      _messages[m.str('id')] = m;
    }
  }

  void _listen() {
    _live?.cancel();
    _live = _app.backend.messages(_id).listen((list) {
      final news = list.any((m) => !m.flag('mine') && !_messages.containsKey(m.str('id')));
      if (mounted) {
        setState(() {
          _isLive = true;
          _take(list);
        });
      }
      if (news) _seen();
    }, onError: (Object e) {
      debugPrint('[messages] live updates stopped: $e');
      _isLive = false;
    });
  }

  void _seen() => unawaited(_app.api.act('markConversationRead', {'conversationId': _id}));

  Future<void> _send() async {
    if (_files.busy) return say(context, context.appNow.t('Wait for your files to finish uploading.'));
    if (_text.text.trim().isEmpty && _files.values.isEmpty) return;
    setState(() => _busy = true);
    final answer = await _app.api.act('sendMessage', {'conversationId': _id, 'clientKey': _key, 'body': _text.text, 'attachments': _files.values});
    if (!mounted) return;
    setState(() => _busy = false);
    if (!answer.ok) return say(context, answer.fieldErrors.values.firstOrNull ?? answer.error ?? '');
    _text.clear();
    _files.clear();
    _key = newKey();
    if (!_isLive) await widget.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c, chat = widget.chat;
    final other = chat.child('other');
    final name = other?.maybe('name') ?? context.t(_app.isCustomer ? 'The technician' : 'The customer');
    final posting = chat.child('posting') ?? const {};
    final sorted = _messages.values.toList()..sort((a, b) => b.str('at').compareTo(a.str('at')));
    return SubPage(
      title: name,
      subtitle: chat.maybe('title'),
      actions: [RoundButton(LucideIcons.ellipsisVertical, label: context.t('More'), onPressed: () => _more(name))],
      body: Column(children: [
        Expanded(
          child: sorted.isEmpty
              ? Center(child: SingleChildScrollView(child: EmptyState(icon: LucideIcons.messageCircle, title: context.t('No messages yet'), body: context.t('Use messages to agree details about the job\'s scope and timing.'))))
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                  itemCount: sorted.length,
                  itemBuilder: (context, i) {
                    final m = sorted[i];
                    final day = formatDate(m.time('at')!, _app.lang);
                    final first = i == sorted.length - 1 || formatDate(sorted[i + 1].time('at')!, _app.lang) != day;
                    return Centered(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (first) Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(day, textAlign: TextAlign.center, style: context.text.bodySmall)),
                        _Bubble(message: m, name: name),
                      ]),
                    );
                  },
                ),
        ),
        if (posting.flag('canPost'))
          DecoratedBox(
            decoration: BoxDecoration(color: c.card, border: Border(top: BorderSide(color: c.border))),
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                child: Centered(
                  child: ListenableBuilder(
                    listenable: _files,
                    builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (_files.items.isNotEmpty || _files.problem != null) Padding(padding: const EdgeInsets.fromLTRB(6, 8, 6, 12), child: UploadTiles(uploads: _files, size: 72)),
                      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        RoundButton(LucideIcons.paperclip, size: 48, label: context.t('Attach photos or PDFs'), front: c.mutedForeground, onPressed: _busy || _files.items.length >= 3 ? null : () async {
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
                            decoration: InputDecoration(hintText: context.t('Write a message'), counterText: '', fillColor: c.muted, contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: c.primary))),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _busy ? const SizedBox.square(dimension: 48, child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2.5))) : RoundButton(LucideIcons.sendHorizontal, size: 48, label: context.t('Send'), back: c.primary, front: c.onPrimary, onPressed: _send),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
          )
        else
          SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: Centered(child: Note(posting.str('reason'))))),
      ]),
    );
  }

  Future<void> _more(String name) async {
    final chat = widget.chat, t = _app.t;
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

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.name});
  final Json message;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.c, mine = message.flag('mine');
    final files = message.list('attachments');
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Semantics(
        container: true,
        label: mine ? context.t('You') : name,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width.clamp(0, maxPageWidth) * 0.78),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: mine ? c.primary : c.muted,
            borderRadius: BorderRadius.only(topLeft: const Radius.circular(20), topRight: const Radius.circular(20), bottomLeft: Radius.circular(mine ? 20 : 5), bottomRight: Radius.circular(mine ? 5 : 20)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (files.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 4, top: 2), child: FilesView(files, size: 120)),
            if (message.str('body').isNotEmpty) SelectionArea(child: Text(message.str('body'), style: context.text.bodyLarge!.copyWith(color: mine ? c.onPrimary : c.foreground, fontSize: 14.5))),
            Text(formatTime(message.time('at')!, context.app.lang), style: context.text.bodySmall!.copyWith(fontSize: 11, color: (mine ? c.onPrimary : c.foreground).withValues(alpha: 0.7))),
          ]),
        ),
      ),
    );
  }
}

/// Opens what a notification or a message is about. Links are the website's own addresses.
Future<void> openLink(BuildContext context, String? link) async {
  final page = link == null ? null : context.appNow.pageFor?.call(link);
  if (page != null) await open(context, page);
}
