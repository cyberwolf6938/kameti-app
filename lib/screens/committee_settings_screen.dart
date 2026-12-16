import 'package:flutter/material.dart';

import '../l10n/strings.dart';

import '../data/store.dart';
import '../widgets/common.dart';

class CommitteeSettingsScreen extends StatefulWidget {
  const CommitteeSettingsScreen({super.key, required this.committeeId});

  final String committeeId;

  @override
  State<CommitteeSettingsScreen> createState() => _CommitteeSettingsScreenState();
}

class _CommitteeSettingsScreenState extends State<CommitteeSettingsScreen> {
  late final TextEditingController _name = TextEditingController(
    text: AppStore.instance.findById(widget.committeeId)?.name ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _endCommittee() async {
    final ok = await confirmAction(
      context,
      title: tr('End this committee?'),
      body: tr('The sheet becomes read-only for everyone. You can still view it.'),
      action: tr('End committee'),
      destructive: true,
    );
    if (ok) AppStore.instance.endCommittee(widget.committeeId);
  }

  Future<void> _deleteCommittee() async {
    final ok = await confirmAction(
      context,
      title: tr('Delete committee?'),
      body: tr('The sheet, chat and history will be removed for all members. This cannot be undone.'),
      action: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    AppStore.instance.deleteCommittee(widget.committeeId);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Committee settings'))),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final c = store.findById(widget.committeeId);
          if (c == null) return const SizedBox.shrink();

          final canManage = c.isAdmin && !c.ended;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(tr('Committee name'), style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              TextField(
                controller: _name,
                enabled: canManage,
              ),
              const SizedBox(height: 8),
              if (canManage)
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => store.renameCommittee(c.id, _name.text),
                    child: Text(tr('Save name')),
                  ),
                ),
              const SizedBox(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('Members can send messages')),
                subtitle: Text(tr('Off means chat is admin-only, like a WhatsApp announcement group.')),
                value: c.membersCanChat,
                onChanged: canManage
                    ? (v) => store.setMembersCanChat(c.id, v)
                    : null,
              ),
              const Divider(height: 40),
              if (canManage) ...[
                OutlinedButton(
                  onPressed: _endCommittee,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: Text(tr('End committee')),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _deleteCommittee,
                  style: TextButton.styleFrom(foregroundColor: cs.error),
                  child: Text(tr('Delete committee')),
                ),
              ] else if (c.isAdmin && c.ended) ...[
                Text(
                  tr('This committee has ended. You can delete it.'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _deleteCommittee,
                  style: FilledButton.styleFrom(
                    backgroundColor: cs.error,
                    foregroundColor: cs.onError,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(tr('Delete committee')),
                ),
              ] else
                Text(
                  c.ended
                      ? tr('This committee has ended.')
                      : tr('Only the admin can change settings.'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
            ],
          );
        },
      ),
    );
  }
}
