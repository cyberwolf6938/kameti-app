import 'package:flutter/material.dart';

import '../l10n/strings.dart';

import '../data/store.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';
import 'home_screen.dart';

/// Google sign-in (free on the Firebase Spark plan; SMS OTP is not).
/// In demo mode the button just opens the app.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _continueWithGoogle() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppStore.instance.signInWithGoogle();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false,
      );
    } catch (e) {
      debugPrint('Sign-in failed: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is StoreException
            ? tr(e.message)
            : tr('Could not sign in. Check your internet and try again.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      body: Stack(
        children: [
          // Brand header.
          Container(
            height: 330,
            decoration: const BoxDecoration(
              gradient: kBrandGradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
            ),
          ),
          Positioned(
            top: -60,
            right: -50,
            child: _Ring(size: 220, opacity: 0.12),
          ),
          Positioned(
            top: 140,
            left: -70,
            child: _Ring(size: 160, opacity: 0.08),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              children: [
                const Center(child: KametiLogo(size: 76)),
                const SizedBox(height: 16),
                Text(
                  tr('Kameti'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.displaySmall?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    tr('Committee accounts made simple'),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 16),
                  ),
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: cs.outlineVariant),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2A1A8A).withValues(alpha: 0.12),
                        blurRadius: 30,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(tr('Log in'), style: theme.textTheme.headlineMedium),
                      const SizedBox(height: 6),
                      Text(
                        tr('Sign in with your Google account to see your committees.'),
                        style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!, style: TextStyle(color: cs.error)),
                      ],
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        onPressed: _busy ? null : _continueWithGoogle,
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                        icon: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text(
                                'G',
                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                              ),
                        label: Text(_busy ? tr('Please wait…') : tr('Continue with Google')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_rounded, size: 14, color: cs.outline),
                    const SizedBox(width: 6),
                    Text(
                      AppStore.instance.isDemo
                          ? tr('Demo version: sample data, nothing is saved')
                          : tr('Your committees are saved securely online'),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.outline),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: opacity), width: 26),
      ),
    );
  }
}
