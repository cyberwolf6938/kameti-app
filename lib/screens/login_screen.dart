import 'package:flutter/material.dart';

import '../l10n/strings.dart';

import '../theme/palette.dart';
import '../widgets/common.dart';
import 'home_screen.dart';

/// Phone OTP login. Auth is mocked for now: any 6 digits are accepted.
/// Replace the delays with Firebase Auth (verifyPhoneNumber / signInWithCredential).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _otp = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) {
      setState(() => _error = tr('Enter a valid mobile number'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _codeSent = true;
    });
  }

  Future<void> _verify() async {
    if (_otp.text.trim().length != 6) {
      setState(() => _error = tr('Enter the 6-digit code'));
      return;
    }
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  void _continueWithGoogle() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (_) => false,
    );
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
                      Text(
                        _codeSent ? tr('Enter the code') : tr('Log in'),
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _codeSent
                            ? tr('We sent a 6-digit code to +92 {phone}', {'phone': _phone.text})
                            : tr('Sign in with your mobile number to see your committees.'),
                        style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 22),
                      if (!_codeSent)
                        TextField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: tr('Mobile number'),
                            hintText: '300 1234567',
                            prefixIcon: Padding(
                              padding: const EdgeInsets.only(left: 14, right: 8),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('🇵🇰', style: TextStyle(fontSize: 18)),
                                  const SizedBox(width: 6),
                                  Text('+92', style: theme.textTheme.titleMedium),
                                ],
                              ),
                            ),
                          ),
                        )
                      else
                        TextField(
                          controller: _otp,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium?.copyWith(letterSpacing: 12),
                          decoration: const InputDecoration(
                            hintText: '••••••',
                            counterText: '',
                          ),
                        ),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(_error!, style: TextStyle(color: cs.error)),
                      ],
                      const SizedBox(height: 18),
                      PrimaryButton(
                        label: _busy
                            ? tr('Please wait…')
                            : (_codeSent ? tr('Verify') : tr('Send code')),
                        icon: _codeSent ? Icons.verified_rounded : Icons.sms_rounded,
                        onPressed: _busy ? null : (_codeSent ? _verify : _sendCode),
                      ),
                      if (_codeSent)
                        TextButton(
                          onPressed: () => setState(() {
                            _codeSent = false;
                            _otp.clear();
                          }),
                          child: Text(tr('Change number')),
                        ),
                      if (!_codeSent) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Expanded(child: Divider()),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(tr('or'), style: theme.textTheme.bodySmall),
                            ),
                            const Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: _continueWithGoogle,
                          icon: Text(
                            'G',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              color: cs.primary,
                            ),
                          ),
                          label: Text(tr('Continue with Google')),
                        ),
                      ],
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
                      tr('Test version: any 6-digit code works'),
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
