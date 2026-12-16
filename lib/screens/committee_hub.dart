import 'package:flutter/material.dart';

import '../l10n/strings.dart';

import '../data/store.dart';
import '../utils/format.dart';
import 'activity_screen.dart';
import 'chat_screen.dart';
import 'committee_settings_screen.dart';
import 'committee_sheet_screen.dart';
import 'live_draw_screen.dart';
import 'members_screen.dart';

/// Shell for one committee: Sheet, Chat and Members tabs plus draw, activity
/// and settings actions in the app bar.
class CommitteeHub extends StatefulWidget {
  const CommitteeHub({super.key, required this.committeeId});

  final String committeeId;

  @override
  State<CommitteeHub> createState() => _CommitteeHubState();
}

class _CommitteeHubState extends State<CommitteeHub> {
  int _tab = 0;

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final c = store.findById(widget.committeeId);
        if (c == null) return const Scaffold(body: SizedBox.shrink());

        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.name, style: theme.textTheme.titleMedium),
                Text(
                  '${formatRs(c.pot)} · ${c.scheduleLabel}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.casino_rounded),
                tooltip: tr('Live draw'),
                onPressed: () => _open(LiveDrawScreen(committeeId: c.id)),
              ),
              IconButton(
                icon: const Icon(Icons.history_rounded),
                tooltip: tr('Activity'),
                onPressed: () => _open(ActivityScreen(committeeId: c.id)),
              ),
              IconButton(
                icon: const Icon(Icons.settings_rounded),
                tooltip: tr('Settings'),
                onPressed: () => _open(CommitteeSettingsScreen(committeeId: c.id)),
              ),
            ],
          ),
          body: IndexedStack(
            index: _tab,
            children: [
              CommitteeSheetScreen(committeeId: c.id),
              ChatScreen(committeeId: c.id),
              MembersScreen(committeeId: c.id),
            ],
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
            ),
            child: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              NavigationDestination(
                icon: Icon(Icons.table_chart_outlined),
                selectedIcon: Icon(Icons.table_chart),
                label: tr('Sheet'),
              ),
              NavigationDestination(
                icon: Icon(Icons.chat_bubble_outline),
                selectedIcon: Icon(Icons.chat_bubble),
                label: tr('Chat'),
              ),
              NavigationDestination(
                icon: Icon(Icons.group_outlined),
                selectedIcon: Icon(Icons.group),
                label: tr('Members'),
              ),
            ],
          ),
          ),
        );
      },
    );
  }
}
