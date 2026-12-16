import 'package:flutter/material.dart';

import '../l10n/strings.dart';

import '../data/store.dart';

/// Admin drags members into the order they receive the committee.
class PayoutOrderScreen extends StatefulWidget {
  const PayoutOrderScreen({super.key, required this.committeeId});

  final String committeeId;

  @override
  State<PayoutOrderScreen> createState() => _PayoutOrderScreenState();
}

class _PayoutOrderScreenState extends State<PayoutOrderScreen> {
  late final List<int> _order;

  @override
  void initState() {
    super.initState();
    _order = [...?AppStore.instance.findById(widget.committeeId)?.rowOrder];
  }

  @override
  Widget build(BuildContext context) {
    final c = AppStore.instance.findById(widget.committeeId);
    if (c == null) return const Scaffold();
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Payout order'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Text(
              tr('Drag members up or down. The member at the top gets the committee first.'),
              style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _order.length,
              onReorder: (from, to) => setState(() {
                if (to > from) to--;
                _order.insert(to, _order.removeAt(from));
              }),
              itemBuilder: (context, i) {
                final m = c.members[_order[i]];
                return Card(
                  key: ValueKey(_order[i]),
                  elevation: 0,
                  color: cs.surfaceContainerLowest,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: cs.primaryContainer,
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w700),
                      ),
                    ),
                    title: Text(m.name),
                    subtitle: Text(tr('Gets {label}', {'label': c.cycleLabels[i]})),
                    trailing: ReorderableDragStartListener(
                      index: i,
                      child: const Icon(Icons.drag_handle_rounded),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: () {
                  AppStore.instance.setPayoutOrder(c.id, _order);
                  Navigator.pop(context);
                },
                child: Text(tr('Save order')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
