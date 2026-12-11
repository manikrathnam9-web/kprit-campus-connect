import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../providers/app_providers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const _slides = [
    _OnboardingSlide(
      eyebrow: 'CAMPUS EVENTS & FESTS',
      title: 'Discover campus events',
      description:
          'Browse technical workshops, national hackathons, cultural fests, and sports tournaments across KPRIT in one tap.',
      icon: Icons.celebration_rounded,
      accent: KpritColors.campusOrange,
      bg: KpritColors.accentContainer,
    ),
    _OnboardingSlide(
      eyebrow: 'VERIFIED UPDATES',
      title: 'Never miss important announcements',
      description:
          'Get instant exam timetables, placement drive alerts, and holiday circulars without digging through chat groups.',
      icon: Icons.campaign_rounded,
      accent: KpritColors.royalBlue,
      bg: KpritColors.royalBlueContainer,
    ),
    _OnboardingSlide(
      eyebrow: 'ONE CAMPUS HUB',
      title: 'Stay connected with your college',
      description:
          'Register for activities, bookmark deadlines, and sync your academic schedule directly with your student profile.',
      icon: Icons.school_rounded,
      accent: KpritColors.navy,
      bg: KpritColors.navyContainer,
    ),
  ];

  Future<void> _finish() async {
    await ref.read(tokenStorageProvider).setOnboardingSeen();
    if (mounted) context.go('/auth');
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: KpritColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: KpritColors.surfaceCard,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: KpritColors.outlineVariant.withValues(alpha: 0.5)),
                            ),
                            child: Image.asset('assets/images/kprit_logo.png', width: 28, height: 28),
                          ),
                          const SizedBox(width: 8),
                          Text('KPRIT Connect', style: KpritTypography.heading(15, color: KpritColors.navy)),
                        ],
                      ),
                      TextButton(
                        onPressed: _finish,
                        child: Text('Skip', style: KpritTypography.body(14, weight: FontWeight.w600, color: KpritColors.royalBlue)),
                      ),
                    ],
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _slides.length,
                      onPageChanged: (idx) => setState(() => _currentPage = idx),
                      itemBuilder: (context, idx) {
                        final slide = _slides[idx];
                        return Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                TweenAnimationBuilder<double>(
                                  key: ValueKey(idx),
                                  tween: Tween(begin: reduce ? 1.0 : 0.88, end: 1.0),
                                  duration: reduce ? Duration.zero : const Duration(milliseconds: 400),
                                  curve: Curves.easeOutBack,
                                  builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                                  child: Container(
                                    width: 196,
                                    height: 196,
                                    decoration: BoxDecoration(
                                      color: KpritColors.surfaceCard,
                                      borderRadius: BorderRadius.circular(28),
                                      border: Border.all(color: KpritColors.outlineVariant.withValues(alpha: 0.4)),
                                      boxShadow: [
                                        BoxShadow(
                                          color: KpritColors.navy.withValues(alpha: 0.06),
                                          blurRadius: 18,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Center(
                                      child: Container(
                                        width: 118,
                                        height: 118,
                                        decoration: BoxDecoration(
                                          color: slide.bg,
                                          borderRadius: BorderRadius.circular(28),
                                        ),
                                        child: Icon(slide.icon, size: 60, color: slide.accent),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                Text(
                                  slide.eyebrow,
                                  style: KpritTypography.body(12, weight: FontWeight.w700, color: slide.accent),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  slide.title,
                                  textAlign: TextAlign.center,
                                  style: KpritTypography.heading(22, weight: FontWeight.w600),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  slide.description,
                                  textAlign: TextAlign.center,
                                  style: KpritTypography.body(14, color: KpritColors.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_slides.length, (i) {
                      final active = i == _currentPage;
                      return GestureDetector(
                        onTap: () => _pageController.animateToPage(
                          i,
                          duration: KpritMotion.surfaceEnter,
                          curve: KpritMotion.decelerate,
                        ),
                        child: AnimatedContainer(
                          duration: reduce ? Duration.zero : KpritMotion.surfaceEnter,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: active ? 28 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: active ? KpritColors.navy : KpritColors.outlineVariant,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      if (_currentPage > 0) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _pageController.previousPage(
                              duration: KpritMotion.surfaceEnter,
                              curve: KpritMotion.decelerate,
                            ),
                            child: const Text('Back'),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: 2,
                        child: KpritPressable(
                          onTap: () {
                            if (_currentPage < _slides.length - 1) {
                              _pageController.nextPage(
                                duration: KpritMotion.surfaceEnter,
                                curve: KpritMotion.decelerate,
                              );
                            } else {
                              _finish();
                            }
                          },
                          child: ElevatedButton(
                            onPressed: () {
                              if (_currentPage < _slides.length - 1) {
                                _pageController.nextPage(
                                  duration: KpritMotion.surfaceEnter,
                                  curve: KpritMotion.decelerate,
                                );
                              } else {
                                _finish();
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _currentPage == _slides.length - 1
                                  ? KpritColors.campusOrange
                                  : KpritColors.navy,
                            ),
                            child: Text(_currentPage == _slides.length - 1 ? 'Get Started' : 'Next'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingSlide {
  final String eyebrow;
  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final Color bg;

  const _OnboardingSlide({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.bg,
  });
}
