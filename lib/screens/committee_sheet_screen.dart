import 'package:flutter/material.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// The shared sheet. Members see everything (read-only). Admin taps a cell
/// to change its payment state.
class CommitteeSheetScreen extends StatelessWidget {
  const CommitteeSheetScreen({super.key, required this.committeeId});

  final String committeeId;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final c = store.findById(committeeId);
        if (c == null) return const SizedBox.shrink();

        final cs = Theme.of(context).colorScheme;
        final canEdit = c.isAdmin && !c.ended;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _PayoutBanner(committee: c),
            const SizedBox(height: 12),
            if (!canEdit)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lock_outline, size: 18, color: cs.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        c.ended
                            ? 'This committee has ended. Read-only.'
                            : 'Read-only · only admin can edit',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            const _Legend(),
            const SizedBox(height: 12),
            _Grid(committee: c, canEdit: canEdit),
          ],
        );
      },
    );
  }
}

class _PayoutBanner extends StatelessWidget {
  const _PayoutBanner({required this.committee});

  final Committee committee;

  @override
  Widget build(BuildContext context) {
    final c = committee;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cycle = c.currentCycle;
    final winner = c.winnerOf(cycle);
    final name = winner == null ? 'Not drawn yet' : c.members[winner].name;

    return KametiCard(
      color: cs.primary,
      child: Row(
        children: [
          Icon(Icons.emoji_events_rounded, color: cs.onPrimary, size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cycle ${cycle + 1} payout · ${c.cycleLabels[cycle]}',
                  style: TextStyle(color: cs.onPrimary.withOpacity(0.8)),
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  style: theme.textTheme.titleLarge?.copyWith(color: cs.onPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  'Receives ${formatRs(c.pot)}',
                  style: TextStyle(color: cs.onPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: const [
        StatusChip(state: PayState.paid),
        StatusChip(state: PayState.pending),
        StatusChip(state: PayState.overdue),
        StatusChip(state: PayState.upcoming),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.committee, required this.canEdit});

  final Committee committee;
  final bool canEdit;

  static const double _nameW = 150;
  static const double _cellW = 68;
  static const double _rowH = 60;
  static const double _headH = 64;

  @override
  Widget build(BuildContext context) {
    final c = committee;
    final cs = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(22),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fixed member column.
          Column(
            children: [
              _NameHeader(width: _nameW, height: _headH),
              for (var m = 0; m < c.members.length; m++)
                InkWell(
                  onTap: c.isAdmin && !c.ended
                      ? () => showRenameMemberDialog(context, c, m)
                      : null,
                  child: _NameCell(
                    member: c.members[m],
                    index: m,
                    width: _nameW,
                    height: _rowH,
                  ),
                ),
            ],
          ),
          // Scrolling cycle columns.
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                children: [
                  Row(
                    children: [
                      for (var k = 0; k < c.cycles; k++)
                        _CycleHeader(
                          committee: c,
                          cycle: k,
                          width: _cellW,
                          height: _headH,
                        ),
                    ],
                  ),
                  for (var m = 0; m < c.members.length; m++)
                    Row(
                      children: [
                        for (var k = 0; k < c.cycles; k++)
                          _PayCell(
                            committee: c,
                            member: m,
                            cycle: k,
                            width: _cellW,
                            height: _rowH,
                            canEdit: canEdit,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NameHeader extends StatelessWidget {
  const _NameHeader({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: width,
      height: height,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Text(
        '#  Member',
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _NameCell extends StatelessWidget {
  const _NameCell({
    required this.member,
    required this.index,
    required this.width,
    required this.height,
  });

  final Member member;
  final int index;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: cs.outlineVariant.withOpacity(0.4))),
      ),
      child: Row(
        children: [
          Text(
            '${index + 1}',
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              member.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          if (member.isAdmin) Icon(Icons.star_rounded, size: 16, color: cs.tertiary),
        ],
      ),
    );
  }
}

class _CycleHeader extends StatelessWidget {
  const _CycleHeader({
    required this.committee,
    required this.cycle,
    required this.width,
    required this.height,
  });

  final Committee committee;
  final int cycle;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isCurrent = cycle == committee.currentCycle;
    final winner = committee.winnerOf(cycle);
    final initials = winner == null ? '—' : committee.members[winner].initials;

    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isCurrent ? cs.primaryContainer.withOpacity(0.35) : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            committee.cycleLabels[cycle],
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: isCurrent ? cs.primary : cs.onSurface,
            ),
          ),
          Text(
            initials,
            style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _PayCell extends StatelessWidget {
  const _PayCell({
    required this.committee,
    required this.member,
    required this.cycle,
    required this.width,
    required this.height,
    required this.canEdit,
  });

  final Committee committee;
  final int member;
  final int cycle;
  final double width;
  final double height;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final state = committee.payments[member][cycle];
    final v = payVisual(context, state);
    final isCurrent = cycle == committee.currentCycle;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isCurrent ? cs.primaryContainer.withOpacity(0.12) : null,
        border: Border(top: BorderSide(color: cs.outlineVariant.withOpacity(0.4))),
      ),
      child: Center(
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _onTap(context),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: v.bg, shape: BoxShape.circle),
            child: Icon(v.icon, size: 18, color: v.fg),
          ),
        ),
      ),
    );
  }

  Future<void> _onTap(BuildContext context) async {
    if (!canEdit) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            committee.ended
                ? 'Committee ended · read-only'
                : 'Only the admin can edit this sheet',
          ),
        ),
      );
      return;
    }

    final picked = await showModalBottomSheet<PayState>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '${committee.members[member].name} · ${committee.cycleLabels[cycle]}',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            for (final s in PayState.values)
              ListTile(
                leading: StatusChip(state: s),
                title: Text(s.label),
                onTap: () => Navigator.pop(ctx, s),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (picked != null) {
      AppStore.instance.setPayment(committee.id, member, cycle, picked);
    }
  }
}
