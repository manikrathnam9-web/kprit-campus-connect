import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kprit_campus_connect/core/network/api_client.dart';
import 'package:kprit_campus_connect/core/storage/token_storage.dart';
import 'package:kprit_campus_connect/core/theme/kprit_theme.dart';
import 'package:kprit_campus_connect/core/widgets/animated_components.dart';
import 'package:kprit_campus_connect/core/widgets/campus_shell.dart';
import 'package:kprit_campus_connect/features/announcements/announcements_screen.dart';
import 'package:kprit_campus_connect/features/auth/auth_screen.dart';
import 'package:kprit_campus_connect/features/calendar/calendar_screen.dart';
import 'package:kprit_campus_connect/features/dashboard/dashboard_screen.dart';
import 'package:kprit_campus_connect/features/events/events_screen.dart';
import 'package:kprit_campus_connect/features/onboarding/onboarding_screen.dart';
import 'package:kprit_campus_connect/features/profile/profile_screen.dart';
import 'package:kprit_campus_connect/models/campus_models.dart';
import 'package:kprit_campus_connect/providers/app_providers.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(UserModel? user)
      : super(
          api: ApiClient(storage: TokenStorage()),
          storage: TokenStorage(),
        ) {
    state = AuthState(initialized: true, user: user, demoModeEnabled: true);
  }
}

void main() {
  final sampleStudent = const UserModel(
    id: 'u1',
    email: 'aarav.sharma@kprit.ac.in',
    fullName: 'Aarav Sharma',
    studentId: '22K91A0542',
    department: 'CSE',
    yearSemester: '3rd Year, Sem VI',
    role: 'student',
  );

  final sampleAdmin = const UserModel(
    id: 'u2',
    email: 'admin@kprit.ac.in',
    fullName: 'Prof. Vikram Kulkarni',
    employeeId: 'KPRIT-ADM-001',
    department: 'Administration',
    role: 'admin',
  );

  final sampleEvents = [
    EventModel(
      id: 'e1',
      title: 'KPRIT TechFest & 24-Hr Hackathon',
      description: '24-hour inter-college hackathon.',
      category: 'Hackathons',
      venue: 'Main Auditorium',
      organizerName: 'IEEE KPRIT',
      startAt: DateTime(2026, 12, 22, 9, 0),
      endAt: DateTime(2026, 12, 23, 9, 0),
      maxSeats: 200,
      registeredCount: 142,
      status: 'open',
      isFeatured: true,
      createdById: 'f1',
      isRegistered: false,
      isSaved: true,
    ),
    EventModel(
      id: 'e2',
      title: 'Generative AI & Cloud Bootcamp',
      description: 'Hands-on AI workshop.',
      category: 'Workshops',
      venue: 'Seminar Hall B',
      organizerName: 'CSE Coding Club',
      startAt: DateTime(2026, 12, 19, 10, 0),
      endAt: DateTime(2026, 12, 19, 16, 0),
      maxSeats: 120,
      registeredCount: 80,
      status: 'open',
      isFeatured: false,
      createdById: 'f1',
      isRegistered: true,
      isSaved: false,
      myPassCode: 'KPR-8492',
    ),
  ];

  final sampleNotices = [
    AnnouncementModel(
      id: 'a1',
      title: 'B.Tech Sem VI Mid-Term Timetable',
      content: 'Exams commence on 05 Jan 2027.',
      topic: 'Exams',
      priority: 'urgent',
      issuerName: 'Examination Cell',
      moderationStatus: 'approved',
      isPinned: true,
      authorId: 'u2',
      isSaved: false,
      publishedAt: DateTime(2026, 12, 10),
    ),
  ];

  testWidgets('Onboarding advances slides smoothly', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: KpritTheme.light(allowRuntimeFonts: false),
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Discover campus events'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Never miss important announcements'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Stay connected with your college'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('Auth screen switches tabs and validates login/registration forms', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => AuthNotifier(
                api: ref.read(apiClientProvider),
                storage: ref.read(tokenStorageProvider),
              )),
        ],
        child: MaterialApp(
          theme: KpritTheme.light(allowRuntimeFonts: false),
          home: const AuthScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Empty login submit triggers validation
    await tester.tap(find.text('Sign In to Campus Hub'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your Student ID or email'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    // Switch to Create Account
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(find.text('Create Student Account'), findsOneWidget);

    // Invalid registration submit shows validation errors
    final createBtn = find.text('Create Student Account');
    await tester.ensureVisible(createBtn);
    await tester.tap(createBtn);
    await tester.pumpAndSettle();
    expect(find.text('Enter your full name'), findsOneWidget);
    expect(find.text('Valid ID required'), findsOneWidget);
    expect(find.text('Enter a valid email address'), findsOneWidget);
  });

  testWidgets('Responsive CampusShell uses BottomNav on mobile and NavigationRail on desktop', (tester) async {
    Widget buildShell(UserModel user) => ProviderScope(
          key: ValueKey('scope_${user.id}'),
          overrides: [
            authStateProvider.overrideWith((ref) => _FakeAuthNotifier(user)),
            eventsProvider.overrideWith((ref) async => sampleEvents),
            announcementsProvider.overrideWith((ref) async => sampleNotices),
            clubsProvider.overrideWith((ref) async => []),
            notificationsProvider.overrideWith((ref) async => const NotificationsState(unreadCount: 2)),
            facultyDashboardProvider.overrideWith((ref) async => {}),
            adminDashboardProvider.overrideWith((ref) async => {'total_users': 10, 'total_events': 5}),
          ],
          child: MaterialApp(
            theme: KpritTheme.light(allowRuntimeFonts: false),
            home: const CampusShell(currentIndex: 0, child: DashboardScreen()),
          ),
        );

    // Mobile 390x844
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(buildShell(sampleStudent));
    await tester.pumpAndSettle();

    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Admin Console'), findsNothing);

    // Desktop 1280x800 with Admin user
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpWidget(buildShell(sampleAdmin));
    await tester.pumpAndSettle();

    expect(find.text('Admin Console'), findsOneWidget);
    expect(find.text('Admin Control Overview'), findsOneWidget);
  });

  testWidgets('Events screen filters by category and respects reduced motion', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _FakeAuthNotifier(sampleStudent)),
          eventsProvider.overrideWith((ref) async => sampleEvents),
        ],
        child: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            theme: KpritTheme.light(allowRuntimeFonts: false),
            home: const EventsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('KPRIT TechFest & 24-Hr Hackathon'), findsOneWidget);
    expect(find.text('Generative AI & Cloud Bootcamp'), findsOneWidget);

    await tester.tap(find.widgetWithText(KpritCategoryChip, 'Workshops'));
    await tester.pumpAndSettle();

    expect(find.text('Generative AI & Cloud Bootcamp'), findsOneWidget);
    expect(find.text('KPRIT TechFest & 24-Hr Hackathon'), findsNothing);
  });

  testWidgets('Announcements screen filters by topic and Calendar renders schedule', (tester) async {
    final notices = [
      ...sampleNotices,
      AnnouncementModel(
        id: 'a2',
        title: 'TCS Ninja Recruitment',
        content: 'Register before 16 Dec.',
        topic: 'Placement',
        priority: 'important',
        issuerName: 'T&P Cell',
        moderationStatus: 'approved',
        isPinned: false,
        authorId: 'u2',
        isSaved: false,
        publishedAt: DateTime(2026, 12, 9),
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _FakeAuthNotifier(sampleStudent)),
          announcementsProvider.overrideWith((ref) async => notices),
        ],
        child: MaterialApp(
          theme: KpritTheme.light(allowRuntimeFonts: false),
          home: const AnnouncementsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('B.Tech Sem VI Mid-Term Timetable'), findsOneWidget);
    expect(find.text('TCS Ninja Recruitment'), findsOneWidget);

    await tester.tap(find.widgetWithText(KpritCategoryChip, 'Placement'));
    await tester.pumpAndSettle();

    expect(find.text('TCS Ninja Recruitment'), findsOneWidget);
    expect(find.text('B.Tech Sem VI Mid-Term Timetable'), findsNothing);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('cal_scope'),
        overrides: [
          authStateProvider.overrideWith((ref) => _FakeAuthNotifier(sampleStudent)),
          calendarEntriesProvider.overrideWith((ref) async => [
                CalendarEntryModel(
                  id: 'c1',
                  title: 'Christmas Campus Holiday',
                  entryType: 'holiday',
                  startAt: DateTime.now(),
                  isAllDay: true,
                  location: 'College Closed',
                ),
              ]),
        ],
        child: MaterialApp(
          theme: KpritTheme.light(allowRuntimeFonts: false),
          home: const CalendarScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Academic Calendar'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Christmas Campus Holiday'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Christmas Campus Holiday'), findsOneWidget);
  });

  testWidgets('Profile screen displays Student ID and opens logout dialog', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _FakeAuthNotifier(sampleStudent)),
          eventsProvider.overrideWith((ref) async => sampleEvents),
          announcementsProvider.overrideWith((ref) async => sampleNotices),
        ],
        child: MaterialApp(
          theme: KpritTheme.light(allowRuntimeFonts: false),
          home: const Scaffold(body: ProfileScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ID: 22K91A0542'), findsOneWidget);
    final logoutTile = find.text('Log Out');
    await tester.scrollUntilVisible(logoutTile, 200);
    await tester.tap(logoutTile);
    await tester.pumpAndSettle();

    expect(find.text('Log out of KPRIT Connect?'), findsOneWidget);
  });
}
