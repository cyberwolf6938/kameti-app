import 'package:flutter/material.dart';

import '../l10n/strings.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.committeeId});

  final String committeeId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send(Committee c) {
    AppStore.instance.sendMessage(c.id, _controller.text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final c = store.findById(widget.committeeId);
        if (c == null) return const SizedBox.shrink();

        final theme = Theme.of(context);
        final cs = theme.colorScheme;
        final messages = store.chatOf(c.id);
        final canSend = !c.ended && (c.isAdmin || c.membersCanChat);

        return Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                border: Border(bottom: BorderSide(color: cs.outlineVariant)),
              ),
              child: PresenceStrip(committee: c),
            ),
            Expanded(
              child: messages.isEmpty
                  ? Center(
                      child: Text(
                        tr('No messages yet'),
                        style: theme.textTheme.bodyMedium?.copyWith(color: cs.outline),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, i) => _Bubble(
                        message: messages[i],
                        mine: messages[i].sender == store.currentUserName,
                      ),
                    ),
            ),
            if (canSend)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          minLines: 1,
                          maxLines: 4,
                          decoration: InputDecoration(
                            hintText: tr('Message the committee'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: tr('Send'),
                        onPressed: () => _send(c),
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              )
            else
              SafeArea(
                top: false,
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline, size: 18, color: cs.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Text(
                        c.ended
                            ? tr('Committee ended · chat closed')
                            : tr('Only admins can send messages'),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final urdu = isUrdu(message.text);

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: mine ? null : () => _moderate(context),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            decoration: BoxDecoration(
              color: mine ? cs.primaryContainer : cs.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        mine ? tr('You ({name})', {'name': message.sender}) : message.sender,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: mine ? cs.onPrimaryContainer : cs.primary,
                        ),
                      ),
                    ),
                    if (message.senderIsAdmin) ...[
                      const SizedBox(width: 6),
                      RoleBadge(isAdmin: true),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                urdu
                    ? UrduText(
                        message.text,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: mine ? cs.onPrimaryContainer : cs.onSurface,
                        ),
                      )
                    : Text(
                        message.text,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: mine ? cs.onPrimaryContainer : cs.onSurface,
                        ),
                      ),
                const SizedBox(height: 4),
                Text(
                  message.time,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _moderate(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text(tr('Report message')),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(tr('Reported to the admin'))),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.block_rounded),
              title: Text(tr('Block sender')),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(tr('{name} blocked', {'name': message.sender}))),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
