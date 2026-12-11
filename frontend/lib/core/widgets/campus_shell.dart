import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/app_providers.dart';
import '../theme/kprit_theme.dart';
import 'animated_components.dart';

class CampusShell extends ConsumerWidget {
  final int currentIndex;
  final Widget child;

  const CampusShell({
    super.key,
    required this.currentIndex,
    required this.child,
  });

  static const _tabs = [
    _NavTab(label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home_rounded, route: '/home'),
    _NavTab(label: 'Events', icon: Icons.event_outlined, activeIcon: Icons.event_rounded, route: '/events'),
    _NavTab(label: 'Notices', icon: Icons.campaign_outlined, activeIcon: Icons.campaign_rounded, route: '/announcements'),
    _NavTab(label: 'Calendar', icon: Icons.calendar_month_outlined, activeIcon: Icons.calendar_month_rounded, route: '/calendar'),
    _NavTab(label: 'Profile', icon: Icons.person_outline, activeIcon: Icons.person_rounded, route: '/profile'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 840;
    final auth = ref.watch(authStateProvider);
    final user = auth.user;
    final notifAsync = ref.watch(notificationsProvider);
    final unreadCount = notifAsync.valueOrNull?.unreadCount ?? 0;
    final reduce = MediaQuery.disableAnimationsOf(context);

    final animatedBody = AnimatedSwitcher(
      duration: reduce ? Duration.zero : KpritMotion.surfaceEnter,
      switchInCurve: KpritMotion.decelerate,
      switchOutCurve: KpritMotion.accelerate,
      transitionBuilder: (widget, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.015, 0),
              end: Offset.zero,
            ).animate(animation),
            child: widget,
          ),
        );
      },
      child: KeyedSubtree(
        key: ValueKey<int>(currentIndex),
        child: child,
      ),
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: KpritColors.background,
        body: Row(
          children: [
            Container(
              width: 240,
              decoration: BoxDecoration(
                color: KpritColors.surfaceCard,
                border: Border(right: BorderSide(color: KpritColors.outlineVariant.withValues(alpha: 0.5))),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset('assets/images/kprit_logo.png', width: 40, height: 40),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('KPRIT Connect', style: KpritTypography.heading(15, color: KpritColors.navy)),
                                Container(
                                  margin: const EdgeInsets.only(top: 2),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: KpritColors.royalBlueContainer,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    (user?.role ?? 'student').toUpperCase(),
                                    style: KpritTypography.body(10, weight: FontWeight.w700, color: KpritColors.onRoyalBlueContainer),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (var i = 0; i < _tabs.length; i++)
                            _RailNavItem(
                              label: _tabs[i].label,
                              icon: _tabs[i].icon,
                              activeIcon: _tabs[i].activeIcon,
                              selected: currentIndex == i,
                              onTap: () => context.go(_tabs[i].route),
                            ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                            child: Divider(),
                          ),
                          _RailNavItem(
                            label: 'Clubs',
                            icon: Icons.groups_outlined,
                            activeIcon: Icons.groups_rounded,
                            selected: false,
                            onTap: () => context.push('/clubs'),
                          ),
                          _RailNavItem(
                            label: 'Submissions',
                            icon: Icons.assignment_outlined,
                            activeIcon: Icons.assignment_rounded,
                            selected: false,
                            onTap: () => context.push('/submissions'),
                          ),
                          _RailNavItem(
                            label: 'Notifications',
                            icon: Icons.notifications_outlined,
                            activeIcon: Icons.notifications_rounded,
                            selected: false,
                            badgeCount: unreadCount,
                            onTap: () => context.push('/notifications'),
                          ),
                          if (user?.isAdmin == true)
                            _RailNavItem(
                              label: 'Admin Console',
                              icon: Icons.admin_panel_settings_outlined,
                              activeIcon: Icons.admin_panel_settings_rounded,
                              selected: false,
                              onTap: () => context.push('/admin'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: animatedBody,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: KpritColors.background,
      body: animatedBody,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: KpritColors.surfaceCard,
          border: Border(top: BorderSide(color: KpritColors.outlineVariant.withValues(alpha: 0.6))),
          boxShadow: [
            BoxShadow(
              color: KpritColors.navy.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 66,
            child: Row(
              children: List.generate(_tabs.length, (i) {
                final tab = _tabs[i];
                final active = i == currentIndex;
                return Expanded(
                  child: InkWell(
                    onTap: () {
                      if (!active) context.go(tab.route);
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: reduce ? Duration.zero : KpritMotion.stateChange,
                          curve: Curves.easeOut,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          decoration: BoxDecoration(
                            color: active
                                ? KpritColors.royalBlueContainer.withValues(alpha: 0.8)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: AnimatedScale(
                            scale: active ? 1.08 : 1.0,
                            duration: reduce ? Duration.zero : KpritMotion.stateChange,
                            child: Icon(
                              active ? tab.activeIcon : tab.icon,
                              size: 22,
                              color: active ? KpritColors.royalBlue : KpritColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tab.label,
                          style: KpritTypography.body(
                            11,
                            weight: active ? FontWeight.w700 : FontWeight.w500,
                            color: active ? KpritColors.royalBlue : KpritColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTab {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;

  const _NavTab({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.route,
  });
}

class _RailNavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  const _RailNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: KpritPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : KpritMotion.stateChange,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? KpritColors.royalBlueContainer.withValues(alpha: 0.75) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                selected ? activeIcon : icon,
                color: selected ? KpritColors.royalBlue : KpritColors.onSurfaceVariant,
                size: 21,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: KpritTypography.body(
                    13,
                    weight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? KpritColors.navy : KpritColors.onSurfaceVariant,
                  ),
                ),
              ),
              if (badgeCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: KpritColors.orangeBright,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: KpritTypography.body(10, weight: FontWeight.w700, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
