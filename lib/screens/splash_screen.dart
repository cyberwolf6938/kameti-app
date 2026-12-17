import 'package:flutter/material.dart';

import '../ads/ads.dart';
import '../l10n/strings.dart';

import '../theme/palette.dart';
import '../widgets/common.dart';
import '../data/store.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: 1600), () {
      if (!mounted) return;
      // Already signed in: straight to the dashboard.
      final signedIn = AppStore.instance.signedIn;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => signedIn ? const HomeScreen() : OnboardingScreen(),
        ),
      );
      if (signedIn) {
        Ads.showAppOpenOnColdStart();
      } else {
        Ads.skipAppOpen();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: kBrandGradient),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.7, end: 1),
            duration: Duration(milliseconds: 900),
            curve: Curves.easeOutBack,
            builder: (context, v, child) => Opacity(
              opacity: ((v - 0.7) / 0.3).clamp(0.0, 1.0),
              child: Transform.scale(scale: v, child: child),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                KametiLogo(size: 110),
                SizedBox(height: 22),
                Text(
                  tr('Kameti'),
                  style: Theme.of(context)
                      .textTheme
                      .displaySmall
                      ?.copyWith(color: Colors.white),
                ),
                SizedBox(height: 6),
                Text(
                  tr('Committee accounts made simple'),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 18),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  static List<_OnboardPage> get _pages => [
    _OnboardPage(
      icon: Icons.groups_rounded,
      title: tr('Committees, organised'),
      body: tr('Create a kameti sheet in minutes and share it with every member.'),
    ),
    _OnboardPage(
      icon: Icons.casino_rounded,
      title: tr('Fair, live draws'),
      body: tr('Watch the draw together. Everyone sees the same result, live.'),
    ),
    _OnboardPage(
      icon: Icons.payments_rounded,
      title: tr('Payments at a glance'),
      body: tr('Tick who has paid each cycle. Members see exactly where things stand.'),
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isLast = _page == _pages.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: _finish, child: Text(tr('Skip'))),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) {
                    final p = _pages[i];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            gradient: kBrandGradient,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF3511DF).withValues(alpha: 0.3),
                                blurRadius: 30,
                                offset: const Offset(0, 14),
                              ),
                            ],
                            borderRadius: BorderRadius.circular(40),
                          ),
                          child: Icon(p.icon, size: 72, color: Colors.white),
                        ),
                        const SizedBox(height: 36),
                        Text(
                          p.title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          p.body,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _page ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? cs.primary : cs.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: isLast ? tr('Get started') : tr('Next'),
                onPressed: () {
                  if (isLast) {
                    _finish();
                  } else {
                    _controller.nextPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardPage {
  const _OnboardPage({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;
}
