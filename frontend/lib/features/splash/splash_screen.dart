import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../providers/app_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _fadeIn;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _logoScale = Tween<double>(begin: 0.85, end: 1.0)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _fadeIn = CurvedAnimation(parent: _controller, curve: KpritMotion.decelerate);
    _controller.forward();
    _bootstrapAndRoute();
  }

  Future<void> _bootstrapAndRoute() async {
    await ref.read(authStateProvider.notifier).bootstrap();
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (!mounted || _navigated) return;
    _proceed();
  }

  Future<void> _proceed() async {
    if (_navigated) return;
    _navigated = true;
    final auth = ref.read(authStateProvider);
    if (auth.isAuthenticated) {
      context.go('/home');
      return;
    }
    final seen = await ref.read(tokenStorageProvider).hasSeenOnboarding();
    if (!mounted) return;
    context.go(seen ? '/auth' : '/onboarding');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: KpritColors.navy,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A1B35), KpritColors.navy, Color(0xFF143563)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    FadeTransition(
                      opacity: reduce ? const AlwaysStoppedAnimation(1.0) : _fadeIn,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: KpritColors.orangeBright,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'KPRIT OFFICIAL PORTAL',
                              style: KpritTypography.body(11, weight: FontWeight.w600, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Column(
                      children: [
                        ScaleTransition(
                          scale: reduce ? const AlwaysStoppedAnimation(1.0) : _logoScale,
                          child: Container(
                            width: 140,
                            height: 140,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: KpritColors.orangeBright.withValues(alpha: 0.45),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.28),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.asset('assets/images/kprit_logo.png', fit: BoxFit.contain),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        FadeTransition(
                          opacity: reduce ? const AlwaysStoppedAnimation(1.0) : _fadeIn,
                          child: Column(
                            children: [
                              Text(
                                'KPRIT Campus Connect',
                                textAlign: TextAlign.center,
                                style: KpritTypography.heading(28, weight: FontWeight.w700, color: Colors.white),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Your Campus. Your Community. One Connection.',
                                textAlign: TextAlign.center,
                                style: KpritTypography.body(15, color: KpritColors.navyContainer),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        KpritPressable(
                          onTap: _proceed,
                          child: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _proceed,
                              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                              label: const Text('Explore Campus Hub'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: KpritColors.campusOrange,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 15),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: KpritColors.orangeBright,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Syncing academic calendar & notices',
                              style: KpritTypography.body(12, color: KpritColors.navyContainer),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
