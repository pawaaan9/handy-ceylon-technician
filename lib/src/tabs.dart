import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

import 'account.dart';
import 'home.dart';
import 'jobs.dart';
import 'requests.dart';

/// The five main pages.
class TechnicianTabs extends StatefulWidget {
  const TechnicianTabs({super.key});

  static const home = 0, requests = 1, jobs = 2, messages = 3, account = 4;

  /// Moves to another tab from anywhere inside them.
  static void go(BuildContext context, int tab) => context.findAncestorStateOfType<_TechnicianTabsState>()?._go(tab);

  @override
  State<TechnicianTabs> createState() => _TechnicianTabsState();
}

class _TechnicianTabsState extends State<TechnicianTabs> {
  int _tab = 0;
  void _go(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (left, _) => left ? null : _go(0),
      child: Scaffold(
        body: TabPages(current: _tab, pages: [
          (_) => const HomePage(),
          (_) => const RequestsPage(),
          (_) => const JobsPage(),
          (context) => SheetPage(
                top: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(context.t('Messages'), style: context.text.headlineMedium!.copyWith(color: Colors.white))),
                body: ListView(padding: const EdgeInsets.fromLTRB(20, 26, 20, 32), children: [Centered(child: ChatsPage(empty: context.t('Once you answer a request, you can talk to the customer here.')))]),
              ),
          (_) => const AccountPage(),
        ]),
        bottomNavigationBar: TabsBar(
          current: _tab,
          onTap: _go,
          items: [
            (icon: LucideIcons.house, label: context.t('Home#page'), badge: 0),
            (icon: LucideIcons.inbox, label: context.t('Requests'), badge: 0),
            (icon: LucideIcons.briefcaseBusiness, label: context.t('Jobs'), badge: 0),
            (icon: LucideIcons.messageCircle, label: context.t('Messages'), badge: app.unreadChats),
            (icon: LucideIcons.user, label: context.t('Account'), badge: 0),
          ],
        ),
      ),
    );
  }
}
