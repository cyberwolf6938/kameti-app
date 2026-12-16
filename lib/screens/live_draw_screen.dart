import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../widgets/common.dart';

/// Live draw. The result is decided in the store first, and the animation
/// only reveals it. In production the decision comes from a Cloud Function
/// so nobody (including the admin) can pick the result on their device.
class LiveDrawScreen extends StatefulWidget {
  const LiveDrawScreen({super.key, required this.committeeId});

  final String committeeId;

  @override
  State<LiveDrawScreen> createState() => _LiveDrawScreenState();
}

class _LiveDrawScreenState extends State<LiveDrawScreen> {
  final Random _rng = Random();
  Timer? _timer;
  int _highlight = 0;
  bool _spinning = false;

  /// While a full draw is being revealed, how many positions are visible.
  /// Null means "show everything that has been drawn".
  int? _revealed;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _spinTo(int target, int memberCount) {
    _timer?.cancel();
    final steps = 24 + _rng.nextInt(12);
    var tick = 0;
    setState(() => _spinning = true);

    _timer = Timer.periodic(const Duration(milliseconds: 90), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      tick++;
      if (tick >= steps) {
        t.cancel();
        setState(() {
          _highlight = target;
          _spinning = false;
        });
      } else {
        setState(() => _highlight = (_highlight + 1) % memberCount);
      }
    });
  }

  void _spinNextCycle(Committee c) {
    final winner = AppStore.instance.spinNextCycle(c.id);
    if (winner < 0) return;
    _spinTo(winner, c.members.length);
  }

  void _drawAll(Committee c) {
    if (!AppStore.instance.drawAll(c.id)) return;

    _timer?.cancel();
    _revealed = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 700), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _revealed = (_revealed ?? 0) + 1;
        if (_revealed! >= c.members.length) {
          _revealed = null;
          t.cancel();
        }
      });
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Live draw')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final c = store.findById(widget.committeeId);
          if (c == null) return const SizedBox.shrink();

          final shown = _revealed ?? c.payoutOrder.length;
          final canDraw = c.isAdmin && !c.ended && !c.fullyDrawn;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: cs.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'LIVE · ${c.members.length}',
                      style: TextStyle(color: cs.onError, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    child: Text(
                      c.name,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              KametiCard(
                child: Column(
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (var m = 0; m < c.members.length; m++)
                          _MemberChip(
                            label: '#${m + 1} ${c.members[m].name.split(' ').first}',
                            active: m == _highlight && _spinning,
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _spinning ? 'Spinning…' : 'KAMETI',
                      style: theme.textTheme.headlineMedium?.copyWith(color: cs.primary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (canDraw)
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _spinning ? null : () => _spinNextCycle(c),
                        icon: const Icon(Icons.casino_rounded),
                        label: const Text('Spin next'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _spinning ? null : () => _drawAll(c),
                        icon: const Icon(Icons.shuffle_rounded),
                        label: const Text('Draw all'),
                      ),
                    ),
                  ],
                )
              else if (!c.isAdmin)
                Text(
                  'Only the admin can start a draw. Everyone can watch live.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              const SizedBox(height: 24),
              Text('Draw order', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              for (var k = 0; k < c.cycles; k++)
                _OrderRow(committee: c, cycle: k, revealed: k < shown),
            ],
          );
        },
      ),
    );
  }
}

class _MemberChip extends StatelessWidget {
  const _MemberChip({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 80),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: active ? cs.primary : cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? cs.onPrimary : cs.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.committee,
    required this.cycle,
    required this.revealed,
  });

  final Committee committee;
  final int cycle;
  final bool revealed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = committee;
    final winner = c.winnerOf(cycle);

    String status;
    Color tone;
    if (cycle < c.currentCycle) {
      status = 'Paid out';
      tone = cs.onSurfaceVariant;
    } else if (cycle == c.currentCycle) {
      status = 'Current';
      tone = cs.primary;
    } else {
      status = 'Upcoming';
      tone = cs.onSurfaceVariant;
    }

    final name = (!revealed || winner == null)
        ? 'Hidden'
        : c.members[winner].name;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: KametiCard(
        child: Row(
          children: [
            Text(
              '${cycle + 1}.',
              style: theme.textTheme.titleMedium?.copyWith(color: tone),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: (!revealed || winner == null) ? cs.outline : cs.onSurface,
                ),
              ),
            ),
            Text(
              revealed && winner != null
                  ? status
                  : c.cycleLabels[cycle],
              style: theme.textTheme.bodySmall?.copyWith(color: tone),
            ),
          ],
        ),
      ),
    );
  }
}
