import 'package:flutter/foundation.dart';

class AppConfig {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');

  static String get apiBaseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.endsWith('/api/v1') ? _envBaseUrl : '$_envBaseUrl/api/v1';
    }
    if (kIsWeb && kReleaseMode) {
      // Production web builds should supply --dart-define=API_BASE_URL=https://<api-host>/api/v1;
      // fallback to same-origin /api/v1 when reverse-proxied behind the same domain.
      return '${Uri.base.origin}/api/v1';
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api/v1';
    }
    return 'http://127.0.0.1:8000/api/v1';
  }

  static String get healthUrl {
    final base = apiBaseUrl;
    if (base.endsWith('/api/v1')) {
      return '${base.substring(0, base.length - 7)}/health';
    }
    return '$base/health';
  }
}
