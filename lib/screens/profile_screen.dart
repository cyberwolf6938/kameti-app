import 'package:flutter/material.dart';

import '../l10n/strings.dart';

import '../data/store.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _goToLogin(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Profile'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: cs.primaryContainer,
                child: Text(
                  tr('TM'),
                  style: TextStyle(
                    color: cs.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(store.currentUserName, style: theme.textTheme.titleLarge),
                  Text(store.currentUserPhone, style: theme.textTheme.bodyMedium),
                ],
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(tr('Theme'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: store,
            builder: (context, _) => SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: ThemeMode.light, label: Text(tr('Light')), icon: Icon(Icons.light_mode_outlined)),
                ButtonSegment(value: ThemeMode.dark, label: Text(tr('Dark')), icon: Icon(Icons.dark_mode_outlined)),
                ButtonSegment(value: ThemeMode.system, label: Text(tr('Phone'))),
              ],
              selected: {store.themeMode},
              onSelectionChanged: (s) => store.setThemeMode(s.first),
            ),
          ),
          const SizedBox(height: 20),
          Text(tr('Language'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: store,
            builder: (context, _) => SegmentedButton<AppLanguage>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: AppLanguage.en, label: Text('English')),
                ButtonSegment(value: AppLanguage.ur, label: Text('اردو')),
              ],
              selected: {store.language},
              onSelectionChanged: (s) {
                store.setLanguage(s.first);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (context.mounted) rebuildAllWidgets(context);
                });
              },
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(tr('Privacy policy')),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(tr('Opens the hosted privacy policy URL'))),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.logout_rounded),
            title: Text(tr('Log out')),
            onTap: () => _goToLogin(context),
          ),
          const Divider(height: 40),
          Text(
            tr('Deleting your account removes your data from Kameti. Committees you admin will be deleted too.'),
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: cs.error,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: () async {
              final ok = await confirmAction(
                context,
                title: tr('Delete account?'),
                body: tr('This removes your account and all committees you admin. This cannot be undone.'),
                action: tr('Delete account'),
                destructive: true,
              );
              if (!ok || !context.mounted) return;
              store.deleteAccount();
              _goToLogin(context);
            },
            child: Text(tr('Delete account')),
          ),
        ],
      ),
    );
  }
}
