import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handy_ceylon_technician/main.dart';
import 'package:handy_ceylon_technician/src/gate.dart';
import 'package:handy_ceylon_technician/src/links.dart';
import 'package:handy_ceylon_technician/src/tabs.dart';
import 'package:handy_core/handy_core.dart';
import 'package:handy_core/testing.dart';

/// Real answers of the website, recorded from its test data.
final _answers = (jsonDecode(File('test/answers.json').readAsStringSync()) as Map).cast<String, dynamic>();

StandInSite _siteOf(String who) => StandInSite((jsonDecode(jsonEncode(_answers[who])) as Map).cast<String, dynamic>());

Future<HandyApp> _open(WidgetTester tester, StandInSite site, {Lang lang = Lang.en, String? look, Size size = const Size(390, 844), double text = 1, StandInBackend? backend}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = FakeViewPadding(top: 47, bottom: 34);
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final app = (await tester.runAsync(() => standInApp(kind: AppKind.technician, site: site, lang: lang, look: look, backend: backend, pageFor: technicianPage)))!;
  await tester.runAsync(app.start);
  await tester.pumpWidget(HandyRoot(app: app, welcome: welcome, home: (_) => const Gate()));
  await _settle(tester);
  return app;
}

/// Answers arrive and pages slide in; waiting for everything to stand still would wait for ever, because some of it always moves.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _see(WidgetTester tester, Finder what) async {
  for (var i = 0; i < 10 && what.evaluate().isEmpty; i++) {
    await _settle(tester);
  }
  expect(what, findsWidgets);
}

BuildContext _here(WidgetTester tester) => tester.element(find.byType(Scaffold).last);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await _settle(tester);
}

/// Every problem Flutter noticed, such as something too wide for the screen.
void _fine(WidgetTester tester, String where) {
  final problem = tester.takeException();
  if (problem != null) fail('$where: ${'$problem'.split('\n').take(3).join(' ')}');
}

Future<void> _toEnd(WidgetTester tester) async {
  final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
  if (list.evaluate().isEmpty) return;
  for (var i = 0; i < 12; i++) {
    final position = tester.state<ScrollableState>(list.last).position;
    if (position.pixels >= position.maxScrollExtent) break;
    position.jumpTo((position.pixels + 500).clamp(0, position.maxScrollExtent));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(() => loadLetters('packages/handy_core'));

  // Every recorded page, as a link.
  final pages = <(String, String)>[
    for (final MapEntry(key: who, :value) in _answers.entries)
      for (final screen in ((value as Map)['screens'] as Map).keys.cast<String>())
        if (switch (screen.split('?id=')) {
              ['technician/job', final id] => '/technician/jobs/$id',
              ['technician/request', final id] => '/technician/requests/$id',
              ['conversation', final id] => '/technician/jobs#messages-$id',
              ['technician/profile'] => '/technician/profile',
              ['technician/calendar'] => '/technician/calendar',
              ['technician/earnings'] => '/technician/earnings',
              ['technician/reviews'] => '/technician/reviews',
              ['technician/requests'] => '/technician/requests',
              ['technician/application'] => '/technician/application',
              _ => null,
            }
            case final link?)
          (who, link),
  ];

  for (final (name, size, text) in const [('a small phone', Size(320, 568), 1.0), ('a phone with large letters', Size(390, 844), 1.3), ('a tablet', Size(820, 1180), 1.0), ('a phone on its side', Size(844, 390), 1.0)]) {
    for (final lang in Lang.values) {
      testWidgets('every page fits $name in ${lang.name}', (tester) async {
        final look = lang == Lang.si ? 'dark' : 'light';
        for (final who in _answers.keys) {
          await _open(tester, _siteOf(who), lang: lang, look: look, size: size, text: text);
          _fine(tester, '$who, start');
          await _toEnd(tester);
          _fine(tester, '$who, start, scrolled');
          for (final (owner, link) in pages) {
            if (owner != who) continue;
            final page = technicianPage(link)!;
            unawaited(open(_here(tester), page));
            await _settle(tester);
            _fine(tester, link);
            expect(find.byIcon(LucideIcons.searchX), findsNothing, reason: '$link was not found');
            await _toEnd(tester);
            _fine(tester, '$link, scrolled');
            Navigator.of(_here(tester)).pop();
            await _settle(tester);
          }
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }

  testWidgets('every tab opens', (tester) async {
    await _open(tester, _siteOf('kamal'));
    for (final (tab, sight) in [(TechnicianTabs.requests, 'Job requests'), (TechnicianTabs.jobs, 'My jobs'), (TechnicianTabs.messages, 'No messages yet'), (TechnicianTabs.account, 'Kamal Silva'), (TechnicianTabs.home, 'Work under way')]) {
      TechnicianTabs.go(_here(tester), tab);
      await _settle(tester);
      expect(find.text(sight), findsWidgets);
      _fine(tester, sight);
    }
  });

  testWidgets('going online asks the website, which decides', (tester) async {
    final site = _siteOf('kamal')..refuse['setAvailability'] = 'Finish your urgent job first.';
    await _open(tester, site);
    await tester.tap(find.byType(Switch).first);
    await _settle(tester);
    expect(site.done.map((d) => d.name), contains('setAvailability'));
    expect(find.text('Finish your urgent job first.'), findsOneWidget);
  });

  testWidgets('a reported problem is put right by asking the customer again', (tester) async {
    final site = _siteOf('kamal');
    await _open(tester, site);
    final link = pages.firstWhere((p) => p.$1 == 'kamal' && p.$2.startsWith('/technician/jobs/')).$2;
    unawaited(open(_here(tester), technicianPage(link)!));
    await _settle(tester);
    expect(find.text('Problem reported'), findsWidgets);
    await _tap(tester, "I've put it right");
    await tester.enterText(find.byType(TextField).first, 'Resealed the joint and ran the tap for ten minutes.');
    await _tap(tester, 'Ask the customer to confirm');
    final asked = site.done.singleWhere((d) => d.name == 'requestCompletion').values! as Map;
    expect(asked, containsPair('bookingId', link.split('/').last));
    expect(asked, containsPair('notes', 'Resealed the joint and ran the tap for ten minutes.'));
  });

  testWidgets('someone who applied sees where the application stands', (tester) async {
    await _open(tester, _siteOf('ruwan'));
    expect(find.text('Ruwan Bandara'), findsWidgets);
    expect(find.byType(TechnicianTabs), findsNothing);
  });

  testWidgets('signing in, and what happens without a connection', (tester) async {
    final site = _siteOf('kamal');
    await _open(tester, site, backend: StandInBackend());
    expect(find.text('Get started'), findsOneWidget);
    await _tap(tester, 'Log in');
    await tester.enterText(find.byType(TextField).at(0), 'kamal@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'wrong');
    await _tap(tester, 'Log in');
    expect(find.text('Incorrect email or password.'), findsOneWidget);
    site.offline = true;
    await tester.enterText(find.byType(TextField).at(1), 'right');
    await _tap(tester, 'Log in');
    await _see(tester, find.text("You're offline"));
    site.offline = false;
    await _tap(tester, 'Try again');
    await _see(tester, find.byType(TechnicianTabs));
  });
}
