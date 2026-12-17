import 'package:flutter/material.dart';

import '../l10n/strings.dart';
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
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: v.bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(v.icon, size: 16, color: v.fg),
          SizedBox(width: 4),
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
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        isAdmin ? tr('Admin') : tr('Member'),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: color != null || dark
            ? null
            : [
                BoxShadow(
                  color: Color(0xFF2A1A8A).withValues(alpha: 0.06),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Material(
      color: color ?? cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: color != null ? BorderSide.none : BorderSide(color: cs.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(18),
          child: child,
        ),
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
      minimumSize: Size.fromHeight(56),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      textStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
          child: Text(tr('Cancel')),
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
      title: Text(tr('Member name')),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(hintText: tr('e.g. Ahmed')),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: Text(tr('Save')),
        ),
      ],
    ),
  );
  controller.dispose();
  if (name != null && name.trim().isNotEmpty) {
    AppStore.instance.renameMember(committee.id, index, name);
  }
}


/// The Kameti logo: members in a circle around a K, one gold (the winner).
class KametiLogo extends StatelessWidget {
  const KametiLogo({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.23),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF3511DF).withValues(alpha: 0.35),
            blurRadius: size * 0.35,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: Image.asset('assets/logo.png', width: size, height: size),
    );
  }
}

/// Round avatar with initials and an online / offline dot.
class PresenceAvatar extends StatelessWidget {
  const PresenceAvatar({
    super.key,
    required this.member,
    this.radius = 20,
    this.showDot = true,
  });

  final Member member;
  final double radius;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dot = radius * 0.55;
    return SizedBox(
      width: radius * 2,
      height: radius * 2,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: radius,
            backgroundColor: member.online ? cs.primary : cs.surfaceContainerHigh,
            child: Text(
              member.initials,
              style: TextStyle(
                fontSize: radius * 0.7,
                fontWeight: FontWeight.w700,
                color: member.online ? cs.onPrimary : cs.onSurfaceVariant,
              ),
            ),
          ),
          if (showDot)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  color: member.online ? kOnline : cs.outline,
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.surfaceContainerLowest, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "5 online" strip with stacked avatars. Presence comes from the Realtime
/// Database (simulated in demo mode).
class PresenceStrip extends StatelessWidget {
  const PresenceStrip({
    super.key,
    required this.committee,
    this.label,
    this.watching = false,
  });

  final Committee committee;
  final String? label;

  /// Count members on the live draw screen instead of members online.
  final bool watching;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    // In demo mode nobody really watches, so online stands in for it.
    bool on(Member m) =>
        watching && !AppStore.instance.isDemo ? m.watching : m.online;
    final members = [...committee.members]
      ..sort((a, b) => (on(b) ? 1 : 0) - (on(a) ? 1 : 0));
    final online = members.where(on).length;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => showPresenceSheet(context, committee),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              height: 32,
              width: 22.0 * (members.length.clamp(1, 6) - 1) + 32,
              child: Stack(
                children: [
                  for (var i = 0; i < members.length.clamp(0, 6); i++)
                    Positioned(
                      left: 22.0 * i,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.surface, width: 2),
                        ),
                        child: PresenceAvatar(member: members[i], radius: 14, showDot: false),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(color: kOnline, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                tr('{n} {label} · {m} offline', {'n': online, 'label': label ?? tr('online'), 'm': members.length - online}),
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

Future<void> showPresenceSheet(BuildContext context, Committee c) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final cs = theme.colorScheme;
      final members = [...c.members]
        ..sort((a, b) => (b.online ? 1 : 0) - (a.online ? 1 : 0));
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              Text(tr('Who\'s online'), style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final m in members)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: PresenceAvatar(member: m),
                  title: Text(m.name),
                  subtitle: Text(
                    m.online ? tr('Online') : tr('Offline'),
                    style: TextStyle(color: m.online ? kOnline : cs.onSurfaceVariant),
                  ),
                  trailing: m.isAdmin ? const RoleBadge(isAdmin: true) : null,
                ),
            ],
          ),
        ),
      );
    },
  );
}
