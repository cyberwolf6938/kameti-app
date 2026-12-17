import 'package:flutter/material.dart';

import '../ads/ads.dart';
import '../l10n/strings.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../theme/palette.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'payout_order_screen.dart';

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
        final canEdit = c.canEditSheet;

        return Column(
          children: [
            Expanded(child: _sheetList(context, c, cs, canEdit)),
            AdBanner(adUnitId: Ads.sheetBanner),
          ],
        );
      },
    );
  }

  Widget _sheetList(BuildContext context, Committee c, ColorScheme cs, bool canEdit) {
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
                            ? tr('This committee has ended. Read-only.')
                            : tr('Read-only · only admin can edit'),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else if (!c.isAdmin)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 18, color: cs.onPrimaryContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr('You can edit one payment. After that the sheet is read-only.'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onPrimaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            const _Legend(),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.installments > 1
                        ? '${formatRs(c.amountPerMember)} ${c.payFrequency.label} · ' +
                            tr('{n} payments per {period}', {'n': c.installments, 'period': tr(c.frequency == Frequency.weekly ? 'week' : 'month')})
                        : tr('Rows are in payout order'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
                if (canEdit && c.isAdmin)
                  TextButton.icon(
                    icon: const Icon(Icons.swap_vert_rounded),
                    label: Text(tr('Payout order')),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PayoutOrderScreen(committeeId: c.id),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _Grid(committee: c, canEdit: canEdit),
          ],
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
    final cycle = c.currentCycle;
    final winner = c.winnerOf(cycle);
    final name = winner == null ? tr('Not drawn yet') : c.members[winner].name;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: kBrandGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3511DF).withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.emoji_events_rounded, color: kGold, size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Cycle {n} payout · {label}', {'n': cycle + 1, 'label': c.cycleLabels[cycle]}),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  style: theme.textTheme.titleLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('Receives {amount}', {'amount': formatRs(c.pot)}),
                  style: TextStyle(color: Colors.white),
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
    return const FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          StatusChip(state: PayState.paid),
          SizedBox(width: 6),
          StatusChip(state: PayState.pending),
          SizedBox(width: 6),
          StatusChip(state: PayState.overdue),
          SizedBox(width: 6),
          StatusChip(state: PayState.upcoming),
        ],
      ),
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
    final order = c.rowOrder;

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cs.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fixed member column.
          Column(
            children: [
              _NameHeader(width: _nameW, height: _headH),
              for (var r = 0; r < order.length; r++)
                InkWell(
                  onTap: c.isAdmin && !c.ended
                      ? () => showRenameMemberDialog(context, c, order[r])
                      : null,
                  child: _NameCell(
                    member: c.members[order[r]],
                    index: r,
                    payout: r < c.payoutOrder.length ? c.cycleLabels[r] : null,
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
                  for (final m in order)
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
        tr('#  Member'),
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
    required this.payout,
    required this.width,
    required this.height,
  });

  final Member member;
  final int index;
  final String? payout;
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
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  payout == null ? tr('Not drawn') : tr('Gets {label}', {'label': payout}),
                  style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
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
    final n = committee.installments;
    final count = committee.paidCount[member][cycle];
    final showCount = n > 1 && state != PayState.paid && count > 0;
    final receives = committee.winnerOf(cycle) == member;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isCurrent ? cs.primaryContainer.withOpacity(0.12) : null,
        border: Border(top: BorderSide(color: cs.outlineVariant.withOpacity(0.4))),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _onTap(context),
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: v.bg,
                shape: BoxShape.circle,
                border: receives ? Border.all(color: cs.tertiary, width: 2) : null,
              ),
              child: showCount
                  ? Text(
                      '$count/$n',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: v.fg),
                    )
                  : Icon(v.icon, size: 18, color: v.fg),
            ),
          ),
          if (receives)
            Positioned(
              top: 6,
              right: 10,
              child: Icon(Icons.emoji_events_rounded, size: 14, color: cs.tertiary),
            ),
        ],
      ),
    );
  }

  Future<void> _onTap(BuildContext context) async {
    if (!canEdit) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            committee.ended
                ? tr('Committee ended · read-only')
                : tr('Only the admin can edit this sheet'),
          ),
        ),
      );
      return;
    }

    if (committee.installments > 1) {
      await _editCount(context);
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

  Future<void> _editCount(BuildContext context) async {
    final c = committee;
    final n = c.installments;
    var count = c.paidCount[member][cycle];
    var overdue = c.payments[member][cycle] == PayState.overdue;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final theme = Theme.of(ctx);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${c.members[member].name} · ${c.cycleLabels[cycle]}',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatRs(c.amountPerMember)} ${c.payFrequency.label} · ' +
                    tr('{n} payments this {period}', {'n': n, 'period': tr(c.frequency == Frequency.weekly ? 'week' : 'month')}),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        icon: const Icon(Icons.remove_rounded),
                        onPressed: count > 0 ? () => setSheet(() => count--) : null,
                      ),
                      const SizedBox(width: 20),
                      Column(
                        children: [
                          Text('$count / $n', style: theme.textTheme.headlineMedium),
                          Text(
                            tr('{a} of {b}', {'a': formatRs(count * c.amountPerMember), 'b': formatRs(c.perMemberPerCycle)}),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(width: 20),
                      IconButton.filledTonal(
                        icon: const Icon(Icons.add_rounded),
                        onPressed: count < n ? () => setSheet(() => count++) : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => setSheet(() => count = n),
                    child: Text(tr('All paid')),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(tr('Mark overdue')),
                    value: overdue && count < n,
                    onChanged: count < n ? (v) => setSheet(() => overdue = v) : null,
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    child: Text(tr('Save')),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (saved == true) {
      AppStore.instance.setPaidCount(c.id, member, cycle, count, overdue: overdue);
    }
  }
}
