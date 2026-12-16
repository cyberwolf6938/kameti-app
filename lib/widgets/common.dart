import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../theme/palette.dart';

/// Foreground, background and icon used for a payment state.
({Color fg, Color bg, IconData icon}) payVisual(
  BuildContext context,
  PayState state,
) {
  final s = StatusColors.of(context);
  return switch (state) {
    PayState.paid => (
        fg: s.paid,
        bg: s.paidContainer,
        icon: Icons.check_rounded,
      ),
    PayState.pending => (
        fg: s.pending,
        bg: s.pendingContainer,
        icon: Icons.schedule_rounded,
      ),
    PayState.overdue => (
        fg: s.overdue,
        bg: s.overdueContainer,
        icon: Icons.priority_high_rounded,
      ),
    PayState.upcoming => (
        fg: s.upcoming,
        bg: s.upcomingContainer,
        icon: Icons.more_horiz_rounded,
      ),
  };
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.state});

  final PayState state;

  @override
  Widget build(BuildContext context) {
    final v = payVisual(context, state);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: v.bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(v.icon, size: 16, color: v.fg),
          const SizedBox(width: 4),
          Text(
            state.label,
            style: TextStyle(
              color: v.fg,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.isAdmin});

  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = isAdmin ? cs.primaryContainer : cs.secondaryContainer;
    final fg = isAdmin ? cs.onPrimaryContainer : cs.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        isAdmin ? 'Admin' : 'Member',
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class KametiCard extends StatelessWidget {
  const KametiCard({
    super.key,
    required this.child,
    this.onTap,
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: color ?? cs.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: child,
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(56),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    );
    if (icon == null) {
      return FilledButton(onPressed: onPressed, style: style, child: Text(label));
    }
    return FilledButton.icon(
      onPressed: onPressed,
      style: style,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

class UrduText extends StatelessWidget {
  const UrduText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textDirection: TextDirection.rtl,
      style: GoogleFonts.notoNastaliqUrdu(textStyle: style),
    );
  }
}

/// Shows a confirm dialog and returns true if the user confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  bool destructive = false,
}) async {
  final cs = Theme.of(context).colorScheme;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}


/// Lets the admin replace an auto-created name such as "Member 2".
Future<void> showRenameMemberDialog(
  BuildContext context,
  Committee committee,
  int index,
) async {
  final controller = TextEditingController(text: committee.members[index].name);
  controller.selection =
      TextSelection(baseOffset: 0, extentOffset: controller.text.length);
  final name = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Member ka naam'),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'e.g. Ahmed'),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (name != null && name.trim().isNotEmpty) {
    AppStore.instance.renameMember(committee.id, index, name);
  }
}
