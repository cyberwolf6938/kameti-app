import 'package:flutter/material.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'committee_hub.dart';
import 'create_committee_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kameti'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profile',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CreateCommitteeScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('New committee'),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final list = store.committees;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              Text(
                'Hi ${store.currentUserName.split(' ').first}',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    '${list.length} committees · ',
                    style: theme.textTheme.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  UrduText(
                    'میری کمیٹیاں',
                    style: theme.textTheme.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (list.isEmpty)
                const _EmptyState()
              else
                for (final c in list) ...[
                  _CommitteeCard(committee: c),
                  const SizedBox(height: 12),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _CommitteeCard extends StatelessWidget {
  const _CommitteeCard({required this.committee});

  final Committee committee;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = committee;

    return KametiCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CommitteeHub(committeeId: c.id)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(c.name, style: theme.textTheme.titleLarge)),
              RoleBadge(isAdmin: c.isAdmin),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Cycle ${c.currentCycle + 1} of ${c.cycles} · '
            'Next: ${c.cycleLabels[c.currentCycle]} · ${c.frequency.label}',
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
          if (c.ended) ...[
            const SizedBox(height: 6),
            Text('Ended', style: TextStyle(color: cs.error, fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Text('Total pot', style: theme.textTheme.bodyMedium),
              const Spacer(),
              Text(
                formatRs(c.pot),
                style: theme.textTheme.titleLarge?.copyWith(color: cs.primary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(Icons.groups_outlined, size: 64, color: cs.outline),
          const SizedBox(height: 16),
          Text('No committees yet', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Start a new committee as admin, or open an invite link from a friend.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
