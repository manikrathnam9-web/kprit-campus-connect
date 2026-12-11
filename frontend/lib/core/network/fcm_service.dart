import 'package:flutter/foundation.dart';

import 'api_client.dart';

/// Firebase Cloud Messaging integration wrapper.
/// Requires `flutterfire configure` + `google-services.json` (Android) / `GoogleService-Info.plist` (iOS)
/// and `FIREBASE_CREDENTIALS_JSON` on the FastAPI backend to deliver live remote push notifications.
class FcmClientService {
  static const bool isFirebaseConfigured = bool.fromEnvironment('FIREBASE_CONFIGURED', defaultValue: false);

  static String get currentPlatform {
    if (kIsWeb) return 'web';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return 'android';
  }

  static Future<void> registerDeviceTokenIfAvailable(ApiClient api, {String? deviceToken}) async {
    if (deviceToken == null || deviceToken.length < 10) return;
    try {
      await api.post(
        '/users/me/device-tokens',
        body: {
          'token': deviceToken,
          'platform': currentPlatform,
        },
      );
    } catch (_) {
      // Non-fatal: in-app notification center continues to operate normally.
    }
  }
}
