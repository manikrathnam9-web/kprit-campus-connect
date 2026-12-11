import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/campus_shell.dart';
import '../../features/admin/admin_console_screen.dart';
import '../../features/announcements/announcements_screen.dart';
import '../../features/auth/auth_screen.dart';
import '../../features/calendar/calendar_screen.dart';
import '../../features/clubs/clubs_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/events/event_details_screen.dart';
import '../../features/events/events_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/submissions/submissions_screen.dart';
import '../../models/campus_models.dart';
import '../../providers/app_providers.dart';

CustomTransitionPage<void> _animatedPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: KpritMotion.surfaceEnter,
    reverseTransitionDuration: KpritMotion.surfaceExit,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(parent: animation, curve: KpritMotion.decelerate);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0.03, 0), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final loc = state.matchedLocation;
      final publicRoutes = {'/splash', '/onboarding', '/auth'};
      if (!auth.initialized) return null;
      if (!auth.isAuthenticated && !publicRoutes.contains(loc)) {
        return '/auth';
      }
      if (auth.isAuthenticated && loc == '/auth') {
        return '/home';
      }
      if (loc == '/admin' && !(auth.user?.isAdmin ?? false)) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', pageBuilder: (c, s) => _animatedPage(s, const SplashScreen())),
      GoRoute(path: '/onboarding', pageBuilder: (c, s) => _animatedPage(s, const OnboardingScreen())),
      GoRoute(path: '/auth', pageBuilder: (c, s) => _animatedPage(s, const AuthScreen())),
      GoRoute(
        path: '/home',
        pageBuilder: (c, s) => _animatedPage(s, const CampusShell(currentIndex: 0, child: DashboardScreen())),
      ),
      GoRoute(
        path: '/events',
        pageBuilder: (c, s) => _animatedPage(s, const CampusShell(currentIndex: 1, child: EventsScreen())),
      ),
      GoRoute(
        path: '/events/:id',
        pageBuilder: (c, s) => _animatedPage(
          s,
          EventDetailsScreen(
            eventId: s.pathParameters['id']!,
            initialEvent: s.extra is EventModel ? s.extra as EventModel : null,
          ),
        ),
      ),
      GoRoute(
        path: '/announcements',
        pageBuilder: (c, s) => _animatedPage(s, const CampusShell(currentIndex: 2, child: AnnouncementsScreen())),
      ),
      GoRoute(
        path: '/calendar',
        pageBuilder: (c, s) => _animatedPage(s, const CampusShell(currentIndex: 3, child: CalendarScreen())),
      ),
      GoRoute(
        path: '/profile',
        pageBuilder: (c, s) => _animatedPage(s, const CampusShell(currentIndex: 4, child: ProfileScreen())),
      ),
      GoRoute(path: '/clubs', pageBuilder: (c, s) => _animatedPage(s, const ClubsScreen())),
      GoRoute(path: '/submissions', pageBuilder: (c, s) => _animatedPage(s, const SubmissionsScreen())),
      GoRoute(path: '/notifications', pageBuilder: (c, s) => _animatedPage(s, const NotificationsScreen())),
      GoRoute(path: '/admin', pageBuilder: (c, s) => _animatedPage(s, const AdminConsoleScreen())),
    ],
  );
});
