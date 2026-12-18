import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ads/ads.dart';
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
                  if (store.currentUserEmail.isNotEmpty)
                    Text(store.currentUserEmail, style: theme.textTheme.bodyMedium),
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
            onTap: () {
              final url = store.privacyPolicyUrl;
              if (url == null) {
                AppStore.showMessage('Opens the hosted privacy policy URL');
              } else {
                launchUrl(url, mode: LaunchMode.externalApplication);
              }
            },
          ),
          ValueListenableBuilder<bool>(
            valueListenable: Ads.privacyOptionsRequired,
            builder: (context, required, _) => !required
                ? const SizedBox.shrink()
                : ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.ads_click_outlined),
                    title: Text(tr('Ad privacy choices')),
                    onTap: Ads.showPrivacyOptions,
                  ),
          ),
          if (Ads.debugPanel)
            ValueListenableBuilder<List<String>>(
              valueListenable: Ads.events,
              builder: (context, lines, _) => Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Theme.of(context).colorScheme.outline),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  'Ads debug\n${lines.isEmpty ? '(nothing yet)' : lines.join('\n')}',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.logout_rounded),
            title: Text(tr('Log out')),
            onTap: () async {
              await store.signOut();
              if (context.mounted) _goToLogin(context);
            },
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
              showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (_) => const Center(child: CircularProgressIndicator()),
              );
              try {
                await store.deleteAccount();
                if (!context.mounted) return;
                AppStore.showMessage('Your account was deleted');
                _goToLogin(context);
              } catch (e) {
                if (context.mounted) Navigator.of(context).pop();
                AppStore.reportError(e);
              }
            },
            child: Text(tr('Delete account')),
          ),
        ],
      ),
    );
  }
}
