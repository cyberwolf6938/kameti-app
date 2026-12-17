import 'package:flutter/material.dart';

import '../ads/ads.dart';
import '../l10n/strings.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../theme/palette.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'committee_hub.dart';
import 'create_committee_screen.dart';
import 'profile_screen.dart';

/// Dashboard: what is due, what is coming, and every committee.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _filter = 0; // 0 all, 1 admin, 2 member

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      bottomNavigationBar: AdBanner(adUnitId: Ads.dashboardBanner),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(const CreateCommitteeScreen()),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('New committee')),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final all = store.committees;
            final list = switch (_filter) {
              1 => all.where((c) => c.isAdmin).toList(),
              2 => all.where((c) => !c.isAdmin).toList(),
              _ => all,
            };
            final active = all.where((c) => !c.ended).toList();
            final myIndex = {
              for (final c in active)
                c.id: c.myIndex,
            };
            var dueNow = 0;
            for (final c in active) {
              final i = myIndex[c.id]!;
              if (i < 0) continue;
              final s = c.payments[i][c.currentCycle];
              if (s != PayState.paid) {
                dueNow += c.perMemberPerCycle -
                    c.paidCount[i][c.currentCycle] * c.amountPerMember;
              }
            }
            final totalPot = active.fold<int>(0, (s, c) => s + c.pot);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                // Header.
                Row(
                  children: [
                    const KametiLogo(size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Hello'),
                            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                          ),
                          Text(
                            store.currentUserName,
                            style: theme.textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: tr('Join a committee'),
                      icon: Icon(Icons.group_add_rounded, color: cs.primary),
                      onPressed: () => showJoinDialog(context),
                    ),
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _open(const ProfileScreen()),
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: cs.surfaceContainerLowest,
                        child: Icon(Icons.person_rounded, color: cs.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Hero summary.
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: kBrandGradient,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF3511DF).withValues(alpha: 0.3),
                        blurRadius: 26,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('You pay this cycle'),
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        formatRs(dueNow),
                        style: theme.textTheme.displaySmall?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          _HeroStat(label: tr('Active'), value: '${active.length}'),
                          _HeroDivider(),
                          _HeroStat(label: tr('Total pot'), value: formatRs(totalPot)),
                          _HeroDivider(),
                          _HeroStat(
                            label: tr('Admin'),
                            value: '${all.where((c) => c.isAdmin).length}',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Text(tr('My committees'), style: theme.textTheme.titleLarge),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: 0, label: Text(tr('All'))),
                    ButtonSegment(value: 1, label: Text(tr('Admin'))),
                    ButtonSegment(value: 2, label: Text(tr('Member'))),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (s) => setState(() => _filter = s.first),
                ),
                const SizedBox(height: 14),
                if (list.isEmpty)
                  const _EmptyState()
                else
                  for (final c in list) ...[
                    _CommitteeCard(committee: c, onTap: () => _open(CommitteeHub(committeeId: c.id))),
                    const SizedBox(height: 12),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            label,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _HeroDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 32,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: Colors.white.withValues(alpha: 0.25),
    );
  }
}

class _CommitteeCard extends StatelessWidget {
  const _CommitteeCard({required this.committee, required this.onTap});

  final Committee committee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = committee;
    final winner = c.winnerOf(c.currentCycle);
    final progress = (c.currentCycle + 1) / c.cycles;
    final online = c.members.where((m) => m.online).length;

    return KametiCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  c.name.characters.first.toUpperCase(),
                  style: theme.textTheme.titleLarge?.copyWith(color: cs.primary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr('{n} members · {schedule}', {'n': c.members.length, 'schedule': c.scheduleLabel}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (c.ended)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: cs.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    tr('Ended'),
                    style: TextStyle(
                      color: cs.onErrorContainer,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                )
              else
                RoleBadge(isAdmin: c.isAdmin),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Pot'), style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    Text(
                      formatRs(c.pot),
                      style: theme.textTheme.titleLarge?.copyWith(color: cs.primary),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    tr('This cycle: {label}', {'label': c.cycleLabels[c.currentCycle]}),
                    style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.emoji_events_rounded, size: 16, color: kGold),
                      const SizedBox(width: 4),
                      Text(
                        winner == null ? tr('Not drawn') : c.members[winner].name.split(' ').first,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: cs.surfaceContainerHigh,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                tr('Cycle {n} of {m}', {'n': c.currentCycle + 1, 'm': c.cycles}),
                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              const Spacer(),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(color: kOnline, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                tr('{n} online', {'n': online}),
                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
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
          Text(tr('No committees yet'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            tr('Create a new committee, or open a friend\'s invite link.'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Asks for an invite link (or code) and joins that committee.
Future<void> showJoinDialog(BuildContext context) async {
  final controller = TextEditingController();
  final link = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr('Join a committee')),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(
          hintText: tr('Paste the invite link'),
        ),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: Text(tr('Join')),
        ),
      ],
    ),
  );
  controller.dispose();
  if (link == null || link.trim().isEmpty) return;
  try {
    final name = await AppStore.instance.joinWithLink(link);
    AppStore.showMessage('You joined {name}', {'name': name});
  } catch (e) {
    AppStore.reportError(e);
  }
}
