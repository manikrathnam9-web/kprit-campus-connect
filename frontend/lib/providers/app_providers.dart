import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/storage/token_storage.dart';
import '../models/campus_models.dart';

final Provider<TokenStorage> tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.read(tokenStorageProvider);
  final client = ApiClient(storage: storage);
  client.onUnauthorized = () {
    ref.read(authStateProvider.notifier).forceSignedOut();
  };
  return client;
});

class AuthState {
  final bool initialized;
  final bool isLoading;
  final UserModel? user;
  final String? error;
  final bool demoModeEnabled;

  const AuthState({
    this.initialized = false,
    this.isLoading = false,
    this.user,
    this.error,
    this.demoModeEnabled = false,
  });

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    bool? initialized,
    bool? isLoading,
    UserModel? user,
    bool clearUser = false,
    String? error,
    bool clearError = false,
    bool? demoModeEnabled,
  }) {
    return AuthState(
      initialized: initialized ?? this.initialized,
      isLoading: isLoading ?? this.isLoading,
      user: clearUser ? null : (user ?? this.user),
      error: clearError ? null : (error ?? this.error),
      demoModeEnabled: demoModeEnabled ?? this.demoModeEnabled,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final ApiClient api;
  final TokenStorage storage;

  AuthNotifier({required this.api, required this.storage}) : super(const AuthState());

  Future<void> bootstrap() async {
    bool demoEnabled = false;
    try {
      final resp = await http.get(Uri.parse(AppConfig.healthUrl)).timeout(const Duration(seconds: 4));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        demoEnabled = data['demo_seed_enabled'] as bool? ?? false;
      }
    } catch (_) {}

    final token = await storage.getAccessToken();
    if (token == null || token.isEmpty) {
      state = state.copyWith(initialized: true, clearUser: true, demoModeEnabled: demoEnabled);
      return;
    }

    try {
      final meJson = await api.get('/users/me') as Map<String, dynamic>;
      state = state.copyWith(
        initialized: true,
        user: UserModel.fromJson(meJson),
        demoModeEnabled: demoEnabled,
        clearError: true,
      );
    } catch (_) {
      await storage.clearTokens();
      state = state.copyWith(initialized: true, clearUser: true, demoModeEnabled: demoEnabled);
    }
  }

  Future<void> login(String identifier, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await api.post(
        '/auth/login',
        auth: false,
        body: {
          'identifier': identifier.trim(),
          'password': password,
          'device_info': 'KPRIT Flutter App',
        },
      ) as Map<String, dynamic>;

      final tokens = res['tokens'] as Map<String, dynamic>;
      await storage.saveTokens(
        accessToken: tokens['access_token'] as String,
        refreshToken: tokens['refresh_token'] as String,
        sessionId: tokens['session_id'] as String,
      );
      await refreshProfile();
      state = state.copyWith(isLoading: false, clearError: true);
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
      rethrow;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String studentId,
    required String department,
    required String yearSemester,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await api.post(
        '/auth/register',
        auth: false,
        body: {
          'full_name': fullName.trim(),
          'email': email.trim(),
          'student_id': studentId.trim().toUpperCase(),
          'department': department,
          'year_semester': yearSemester,
          'password': password,
        },
      ) as Map<String, dynamic>;
      state = state.copyWith(isLoading: false, clearError: true);
      return res;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
      rethrow;
    }
  }

  Future<void> verifyEmailOtp(String email, String otpCode) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final res = await api.post(
        '/auth/verify-email',
        auth: false,
        body: {'email': email.trim(), 'otp_code': otpCode.trim()},
      ) as Map<String, dynamic>;

      final tokens = res['tokens'] as Map<String, dynamic>;
      await storage.saveTokens(
        accessToken: tokens['access_token'] as String,
        refreshToken: tokens['refresh_token'] as String,
        sessionId: tokens['session_id'] as String,
      );
      await refreshProfile();
      state = state.copyWith(isLoading: false, clearError: true);
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
      rethrow;
    }
  }

  Future<void> refreshProfile() async {
    final meJson = await api.get('/users/me') as Map<String, dynamic>;
    state = state.copyWith(user: UserModel.fromJson(meJson), initialized: true);
  }

  Future<void> logout() async {
    final refreshToken = await storage.getRefreshToken();
    try {
      await api.post('/auth/logout', body: {'refresh_token': refreshToken});
    } catch (_) {}
    await storage.clearTokens();
    state = state.copyWith(clearUser: true, clearError: true);
  }

  void forceSignedOut() {
    state = state.copyWith(clearUser: true);
  }
}

final StateNotifierProvider<AuthNotifier, AuthState> authStateProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    api: ref.read(apiClientProvider),
    storage: ref.read(tokenStorageProvider),
  );
});

final eventsProvider = FutureProvider.autoDispose<List<EventModel>>((ref) async {
  final auth = ref.watch(authStateProvider);
  if (!auth.isAuthenticated) return [];
  final api = ref.read(apiClientProvider);
  final raw = await api.get('/events') as List<dynamic>;
  return raw.map((e) => EventModel.fromJson(e as Map<String, dynamic>)).toList();
});

final announcementsProvider = FutureProvider.autoDispose<List<AnnouncementModel>>((ref) async {
  final auth = ref.watch(authStateProvider);
  if (!auth.isAuthenticated) return [];
  final api = ref.read(apiClientProvider);
  final raw = await api.get('/announcements') as List<dynamic>;
  return raw.map((e) => AnnouncementModel.fromJson(e as Map<String, dynamic>)).toList();
});

final calendarEntriesProvider = FutureProvider.autoDispose<List<CalendarEntryModel>>((ref) async {
  final auth = ref.watch(authStateProvider);
  if (!auth.isAuthenticated) return [];
  final api = ref.read(apiClientProvider);
  final raw = await api.get('/calendar') as List<dynamic>;
  return raw.map((e) => CalendarEntryModel.fromJson(e as Map<String, dynamic>)).toList();
});

final clubsProvider = FutureProvider.autoDispose<List<ClubModel>>((ref) async {
  final auth = ref.watch(authStateProvider);
  if (!auth.isAuthenticated) return [];
  final api = ref.read(apiClientProvider);
  final raw = await api.get('/clubs') as List<dynamic>;
  return raw.map((e) => ClubModel.fromJson(e as Map<String, dynamic>)).toList();
});

final submissionsProvider = FutureProvider.autoDispose<List<SubmissionModel>>((ref) async {
  final auth = ref.watch(authStateProvider);
  if (!auth.isAuthenticated) return [];
  final api = ref.read(apiClientProvider);
  final raw = await api.get('/submissions') as List<dynamic>;
  return raw.map((e) => SubmissionModel.fromJson(e as Map<String, dynamic>)).toList();
});

class NotificationsState {
  final List<NotificationModel> items;
  final int unreadCount;

  const NotificationsState({this.items = const [], this.unreadCount = 0});
}

final notificationsProvider = FutureProvider.autoDispose<NotificationsState>((ref) async {
  final auth = ref.watch(authStateProvider);
  if (!auth.isAuthenticated) return const NotificationsState();
  final api = ref.read(apiClientProvider);
  final raw = await api.get('/notifications') as Map<String, dynamic>;
  final list = (raw['items'] as List<dynamic>)
      .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>))
      .toList();
  return NotificationsState(items: list, unreadCount: raw['unread_count'] as int? ?? 0);
});

final facultyDashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final auth = ref.watch(authStateProvider);
  if (!auth.isAuthenticated || !(auth.user?.canManageEvents ?? false)) return {};
  final api = ref.read(apiClientProvider);
  return await api.get('/faculty/dashboard') as Map<String, dynamic>;
});

final adminDashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final auth = ref.watch(authStateProvider);
  if (!auth.isAuthenticated || !(auth.user?.isAdmin ?? false)) return {};
  final api = ref.read(apiClientProvider);
  return await api.get('/admin/dashboard') as Map<String, dynamic>;
});
