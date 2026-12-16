import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../models/models.dart';

/// Bottom sheet for creating a read or one-time write link for a member.
Future<void> showInviteSheet(
  BuildContext context,
  Committee committee, {
  int? memberIndex,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _InviteSheet(
      committee: committee,
      initialMember: memberIndex,
    ),
  );
}

class _InviteSheet extends StatefulWidget {
  const _InviteSheet({required this.committee, this.initialMember});

  final Committee committee;
  final int? initialMember;

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  late int _member;
  Access _access = Access.read;
  String? _link;

  @override
  void initState() {
    super.initState();
    _member = widget.initialMember ?? _firstNonAdmin();
  }

  int _firstNonAdmin() {
    final i = widget.committee.members.indexWhere((m) => !m.isAdmin);
    return i < 0 ? 0 : i;
  }

  bool _busy = false;

  Future<void> _generate() async {
    setState(() => _busy = true);
    try {
      final link = await AppStore.instance.createInviteLink(
        widget.committee.id,
        _member,
        _access,
      );
      if (!mounted) return;
      if (link.isEmpty) {
        // The member has joined already: only their access changed.
        Navigator.of(context).pop();
        AppStore.showMessage('{name} has joined already. Access updated.',
            {'name': widget.committee.members[_member].name});
        return;
      }
      setState(() => _link = link);
    } catch (e) {
      AppStore.reportError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.committee;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isWrite = _access == Access.write;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Invite member'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              value: _member,
              decoration: InputDecoration(labelText: tr('Member')),
              items: [
                for (var i = 0; i < c.members.length; i++)
                  if (!c.members[i].isAdmin)
                    DropdownMenuItem(value: i, child: Text(c.members[i].name)),
              ],
              onChanged: (v) => setState(() {
                if (v != null) _member = v;
                _link = null;
              }),
            ),
            const SizedBox(height: 16),
            SegmentedButton<Access>(
              segments: [
                ButtonSegment(
                  value: Access.read,
                  icon: Icon(Icons.visibility_outlined),
                  label: Text(tr('Read')),
                ),
                ButtonSegment(
                  value: Access.write,
                  icon: Icon(Icons.edit_outlined),
                  label: Text(tr('Write')),
                ),
              ],
              selected: {_access},
              onSelectionChanged: (s) => setState(() {
                _access = s.first;
                _link = null;
              }),
            ),
            const SizedBox(height: 10),
            Text(
              isWrite
                  ? tr('One-time link: edit permission works once, then closes.')
                  : tr('Read link: the member can view the whole sheet.'),
              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _busy ? null : _generate,
              icon: const Icon(Icons.link_rounded),
              label: Text(tr('Generate link')),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
            if (_link != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(child: SelectableText(_link!)),
                    IconButton(
                      tooltip: tr('Copy'),
                      icon: const Icon(Icons.copy_rounded),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: _link!));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(tr('Link copied'))),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr('Send this link to the member. They tap it, or open Kameti, tap Join and paste it. The link works once.'),
                style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
