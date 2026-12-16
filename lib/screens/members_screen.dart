import 'package:flutter/material.dart';

import '../l10n/strings.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'invite_sheet.dart';

class MembersScreen extends StatelessWidget {
  const MembersScreen({super.key, required this.committeeId});

  final String committeeId;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final c = store.findById(committeeId);
        if (c == null) return const SizedBox.shrink();

        final theme = Theme.of(context);
        final cs = theme.colorScheme;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (c.isAdmin && !c.ended)
              PrimaryButton(
                label: tr('Invite member'),
                icon: Icons.link_rounded,
                onPressed: () => showInviteSheet(context, c),
              ),
            const SizedBox(height: 16),
            for (var i = 0; i < c.members.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _MemberTile(committee: c, index: i),
              ),
            const SizedBox(height: 8),
            Text(
              tr('Members can view the whole sheet. Edit access is given by the admin only.'),
              style: theme.textTheme.bodySmall?.copyWith(color: cs.outline),
            ),
          ],
        );
      },
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.committee, required this.index});

  final Committee committee;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = committee;
    final m = c.members[index];

    final cycle = c.payoutOrder.indexOf(index);
    final payoutText = cycle < 0
        ? tr('Payout not drawn yet')
        : tr('Payout: {label} (cycle {n})', {'label': c.cycleLabels[cycle], 'n': cycle + 1});

    return KametiCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: cs.primaryContainer,
            child: Text(
              m.initials,
              style: TextStyle(
                color: cs.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  payoutText,
                  style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (m.isAdmin)
            RoleBadge(isAdmin: true)
          else
            _AccessTag(access: m.access),
          if (c.isAdmin && !c.ended)
            IconButton(
              tooltip: tr('Edit name'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showRenameMemberDialog(context, c, index),
            ),
          if (c.isAdmin && !m.isAdmin && !c.ended)
            IconButton(
              tooltip: tr('Invite or change access'),
              icon: const Icon(Icons.share_outlined),
              onPressed: () => showInviteSheet(context, c, memberIndex: index),
            ),
        ],
      ),
    );
  }
}

class _AccessTag extends StatelessWidget {
  const _AccessTag({required this.access});

  final Access access;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isWrite = access == Access.write;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isWrite ? cs.tertiaryContainer : cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        isWrite ? tr('Write') : tr('Read'),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: isWrite ? cs.onTertiaryContainer : cs.onSurfaceVariant,
        ),
      ),
    );
  }
}
