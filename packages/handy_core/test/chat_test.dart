import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handy_core/handy_core.dart';
import 'package:handy_core/testing.dart';

Json _said(String id, String body, {bool mine = false, int minutesAgo = 60}) =>
    {'id': id, 'mine': mine, 'body': body, 'attachments': <Json>[], 'at': DateTime.now().subtract(Duration(minutes: minutesAgo)).toUtc().toIso8601String()};

Notice _notice(String chat, {int count = 1}) => Notice(id: 'n-$chat', type: 'message', title: 'New message from Tharindu', body: 'Hello', link: null, entityId: chat, at: DateTime.now(), count: count);

class _Talk {
  _Talk(this.tester, {List<Json>? messages, bool unread = false}) {
    chat = {
      'id': 'c1', 'requestId': 'r1', 'bookingId': 'b1', 'title': 'Leaking tap', 'other': {'name': 'Tharindu Jayasinghe', 'photoURL': null},
      'posting': {'canPost': true}, 'blockedByMe': false, 'unread': unread, 'reported': false,
      'messages': messages ?? [_said('m1', 'Hello, I can come tomorrow.')],
    };
    site = StandInSite({
      'session': {'user': {'uid': 'person', 'role': 'customer', 'displayName': 'Nimal Perera'}, 'unread': 0},
      'screens': {
        'conversation?id=c1': chat,
        'conversations': [{'id': 'c1', 'requestId': 'r1', 'bookingId': 'b1', 'title': 'Leaking tap', 'other': chat['other'], 'preview': 'Sent 2 files', 'at': DateTime.now().toUtc().toIso8601String(), 'unread': false}],
      },
    });
  }

  final WidgetTester tester;
  late final Json chat;
  late final StandInSite site;
  final backend = StandInBackend(uid: 'person');
  late final HandyApp app;

  Future<void> start({Widget home = const ChatsPage(empty: 'Nothing yet')}) async {
    app = (await tester.runAsync(() => standInApp(kind: AppKind.customer, site: site, backend: backend)))!;
    await tester.runAsync(app.start);
    await tester.pumpWidget(HandyRoot(app: app, welcome: (_) => const SizedBox(), home: (_) => home));
    await settle();
  }

  Future<void> enter() async {
    unawaited(open(tester.element(find.byType(Scaffold).last), const ChatScreen(id: 'c1')));
    await settle();
  }

  Future<void> settle([int times = 5]) async {
    for (var i = 0; i < times; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> write(String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
  }

  /// What the live updates bring: everything so far, newest first.
  Future<void> live(List<Json> more) async {
    backend.chat.add([...more.reversed, ...(chat['messages']! as List).cast<Json>().reversed]);
    await settle();
  }

  List<Json> get sent => [for (final d in site.done) if (d.name == 'sendMessage') (d.values! as Map).cast<String, dynamic>()];
  int count(String action) => site.done.where((d) => d.name == action).length;
  String idOf(Json sent) => Outbox.idOf(chat: 'c1', uid: 'person', key: sent.str('clientKey'));

  Future<void> end() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  }
}

void main() {
  test('a message has the name the website gives it', () {
    // createHash("sha256").update("c1:person:abcdefghijklmnop").digest("base64url").slice(0, 24), as in src/lib/keyed-id.ts
    expect(Outbox.idOf(chat: 'c1', uid: 'person', key: 'abcdefghijklmnop'), 'MNkkgOtwFsPfRqzm6gKGPPsP');
  });

  testWidgets('a message shows at once, and once, however slow the website is', (tester) async {
    final talk = _Talk(tester);
    await talk.start();
    await talk.enter();
    await talk.live(const []);
    final answer = Completer<void>();
    talk.site.slow = answer.future;
    await talk.write('Is 9 in the morning fine?');
    expect(find.text('Is 9 in the morning fine?'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.bySemanticsLabel(RegExp('Sending')), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    await talk.settle();
    // The other phone's copy can be here before the answer is.
    final id = talk.idOf(talk.sent.single);
    await talk.live([_said(id, 'Is 9 in the morning fine?', mine: true, minutesAgo: 0)]);
    expect(find.text('Is 9 in the morning fine?'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Sending')), findsNothing);
    answer.complete();
    await talk.settle();
    expect(find.text('Is 9 in the morning fine?'), findsOneWidget);
    expect(talk.sent, hasLength(1));
    await talk.end();
  });

  testWidgets('several messages go one after the other, in the order they were written', (tester) async {
    final talk = _Talk(tester);
    await talk.start();
    await talk.enter();
    final first = Completer<void>();
    talk.site.slow = first.future;
    await talk.write('One');
    await talk.write('Two');
    await talk.write('Three');
    await talk.settle();
    expect(talk.sent.map((m) => m['body']), ['One']);
    talk.site.slow = null;
    first.complete();
    await talk.settle();
    expect(talk.sent.map((m) => m['body']), ['One', 'Two', 'Three']);
    expect(talk.sent.map((m) => m['clientKey']).toSet(), hasLength(3));
    await talk.end();
  });

  testWidgets('without a connection a message waits, and goes by itself later', (tester) async {
    final talk = _Talk(tester);
    await talk.start();
    await talk.enter();
    await talk.live(const []);
    talk.site.offline = true;
    await talk.write('Are you there?');
    await talk.settle();
    expect(find.text('Are you there?'), findsOneWidget);
    expect(find.text('Not sent'), findsOneWidget);
    await talk.write('Hello?');
    await talk.settle();
    expect(talk.sent, isEmpty);
    talk.site.offline = false;
    await tester.pump(const Duration(seconds: 9));
    await talk.settle();
    expect(talk.sent.map((m) => m['body']), ['Are you there?', 'Hello?']);
    expect(find.text('Not sent'), findsNothing);
    await talk.end();
  });

  testWidgets('trying again sends the same message, not a second one', (tester) async {
    final talk = _Talk(tester);
    await talk.start();
    await talk.enter();
    talk.site.refuse['sendMessage'] = "You're sending messages too quickly. Wait a little and try again.";
    await talk.write('Please bring a ladder');
    await talk.settle();
    expect(find.text("You're sending messages too quickly. Wait a little and try again."), findsOneWidget);
    talk.site.refuse.clear();
    await tester.tap(find.text('Try again'));
    await talk.settle();
    expect(talk.sent, hasLength(2));
    expect(talk.sent.first['clientKey'], talk.sent.last['clientKey']);
    await talk.end();
  });

  testWidgets('when messages were stopped meanwhile, the page says so and the message can be deleted', (tester) async {
    final talk = _Talk(tester);
    await talk.start();
    await talk.enter();
    const why = "Messages can't be sent in this conversation right now.";
    talk.site.refuse['sendMessage'] = why;
    talk.site.screens['conversation?id=c1'] = {...talk.chat, 'posting': {'canPost': false, 'reason': why}};
    await talk.write('Hello');
    await talk.settle();
    expect(find.text(why), findsNWidgets(2));
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Delete'));
    await talk.settle();
    expect(find.text('Hello'), findsNothing);
    expect(find.text(why), findsOneWidget);
    await talk.end();
  });

  testWidgets('when live updates fail, the website is asked, and they start again', (tester) async {
    final talk = _Talk(tester);
    await talk.start();
    await talk.enter();
    talk.backend.chat.addError('permission-denied');
    await talk.settle();
    talk.site.screens['conversation?id=c1'] = {...talk.chat, 'messages': [...talk.chat.list('messages'), _said('m2', 'I am outside.', minutesAgo: 0)]};
    expect(find.text('I am outside.'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await talk.settle();
    expect(find.text('I am outside.'), findsOneWidget);
    expect(talk.backend.listened, hasLength(2));
    // Sent without live updates, a message still ends up in its place.
    await talk.write('Coming');
    talk.site.screens['conversation?id=c1'] = {...talk.chat, 'messages': [_said(talk.app.outbox.of('c1').single.id, 'Coming', mine: true, minutesAgo: 0)]};
    await talk.settle();
    expect(find.text('Coming'), findsOneWidget);
    await talk.end();
    expect(talk.app.outbox.of('c1'), isEmpty);
  });

  testWidgets('leaving at once loses nothing: the message still goes, and what was being written is kept', (tester) async {
    final talk = _Talk(tester);
    await talk.start();
    await talk.enter();
    final answer = Completer<void>();
    talk.site.slow = answer.future;
    await talk.write('One');
    await talk.write('Two');
    await tester.enterText(find.byType(TextField), 'And also');
    Navigator.of(tester.element(find.byType(TextField))).pop();
    await talk.settle();
    talk.site.slow = null;
    answer.complete();
    await talk.settle();
    expect(talk.sent.map((m) => m['body']), ['One', 'Two']);
    await talk.enter();
    expect(find.text('And also'), findsOneWidget);
    await talk.end();
  });

  testWidgets('messages are marked read when they are looked at, not when they are behind another page', (tester) async {
    final talk = _Talk(tester, unread: true);
    await talk.start();
    talk.backend.news.add([_notice('c1', count: 3)]);
    await talk.settle();
    expect(talk.app.unreadChats, 1);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Sent 2 files'), findsOneWidget);
    await talk.enter();
    expect(talk.count('markConversationRead'), 1);
    expect(talk.app.unreadChats, 0);
    unawaited(open(tester.element(find.byType(TextField)), const Scaffold(body: Text('The job'))));
    await talk.settle();
    await talk.live([_said('m2', 'On my way.', minutesAgo: 0)]);
    expect(talk.count('markConversationRead'), 1);
    Navigator.of(tester.element(find.text('The job'))).pop();
    await talk.settle();
    expect(find.text('On my way.'), findsOneWidget);
    expect(talk.count('markConversationRead'), 2);
    await talk.end();
  });

  testWidgets('scrolled up, new messages are counted below, and older ones are fetched', (tester) async {
    final talk = _Talk(tester, messages: [for (var i = 0; i < 100; i++) _said('m$i', 'Message number $i', minutesAgo: 2000 - i * 10)]);
    await talk.start();
    await talk.enter();
    await talk.live(const []);
    expect(find.text('Message number 99'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, 900));
    await talk.settle();
    await talk.live([_said('m100', 'One more', minutesAgo: 0)]);
    expect(find.text('One more'), findsNothing);
    expect(find.descendant(of: find.byType(Badge), matching: find.text('1')), findsOneWidget);
    expect(talk.backend.listened, [50]);
    await tester.tap(find.byTooltip('Latest messages'));
    await talk.settle();
    expect(find.text('One more'), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, 1400));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(talk.backend.listened, [50, 151]);
    await talk.end();
  });

  testWidgets("a person's own words are never taken for the app's", (tester) async {
    final talk = _Talk(tester);
    (talk.site.screens['conversations']! as List).first['preview'] = 'Today';
    await tester.runAsync(() => loadLetters('.'));
    await talk.start();
    expect(find.text('Today'), findsOneWidget);
    await talk.end();
  });

  testWidgets('the bar moves to the tab that was tapped and says which one is open', (tester) async {
    final talk = _Talk(tester);
    var at = 0;
    await talk.start(
      home: StatefulBuilder(
        builder: (context, set) => TabsFrame(
          current: at,
          onTap: (i) => set(() => at = i),
          pages: [for (final name in ['First page', 'Second page', 'Third page']) (_) => Center(child: Text(name))],
          items: const [(icon: LucideIcons.house, label: 'Home', badge: 0), (icon: LucideIcons.inbox, label: 'Requests', badge: 0), (icon: LucideIcons.messageCircle, label: 'Messages', badge: 120)],
        ),
      ),
    );
    final handle = tester.ensureSemantics();
    expect(tester.getSemantics(find.bySemanticsLabel('Home')), containsSemantics(isButton: true, isSelected: true));
    expect(find.bySemanticsLabel('Messages, 120 new'), findsOneWidget);
    expect(find.text('99+'), findsOneWidget);
    await tester.tap(find.text('Messages'));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('Requests')); // changing one's mind on the way
    await talk.settle(8);
    expect(find.text('Second page'), findsOneWidget);
    expect(tester.getSemantics(find.bySemanticsLabel('Requests')), containsSemantics(isButton: true, isSelected: true));
    expect(tester.hasRunningAnimations, isFalse);
    handle.dispose();
    await talk.end();
  });
}
