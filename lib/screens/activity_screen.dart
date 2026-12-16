import 'package:flutter/material.dart';

import '../l10n/strings.dart';

import '../data/store.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key, required this.committeeId});

  final String committeeId;

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Activity'))),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final entries = store.activityOf(committeeId);
          if (entries.isEmpty) {
            return Center(
              child: Text(
                tr('No activity yet'),
                style: theme.textTheme.bodyMedium?.copyWith(color: cs.outline),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final e = entries[i];
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.history_rounded, size: 20, color: cs.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.display, style: theme.textTheme.bodyLarge),
                          const SizedBox(height: 4),
                          Text(
                            e.time,
                            style: theme.textTheme.bodySmall?.copyWith(color: cs.outline),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
