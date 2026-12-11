import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../storage/token_storage.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final dynamic detail;

  ApiException(this.statusCode, this.message, {this.detail});

  @override
  String toString() => message;
}

class ApiClient {
  final TokenStorage storage;
  final http.Client _http;
  Completer<bool>? _refreshCompleter;
  void Function()? onUnauthorized;

  ApiClient({required this.storage, http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  Future<dynamic> get(String path, {Map<String, String>? query, bool auth = true}) {
    return _request('GET', path, query: query, auth: auth);
  }

  Future<dynamic> post(String path, {Object? body, bool auth = true}) {
    return _request('POST', path, body: body, auth: auth);
  }

  Future<dynamic> patch(String path, {Object? body, bool auth = true}) {
    return _request('PATCH', path, body: body, auth: auth);
  }

  Future<dynamic> put(String path, {Object? body, bool auth = true}) {
    return _request('PUT', path, body: body, auth: auth);
  }

  Future<dynamic> delete(String path, {bool auth = true}) {
    return _request('DELETE', path, auth: auth);
  }

  Uri _buildUri(String path, Map<String, String>? query) {
    final base = AppConfig.apiBaseUrl;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$base$cleanPath');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: query);
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool auth = true,
    bool retried = false,
  }) async {
    final uri = _buildUri(path, query);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth) {
      final token = await storage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    http.Response resp;
    final encodedBody = body != null ? jsonEncode(body) : null;
    try {
      switch (method) {
        case 'GET':
          resp = await _http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
          break;
        case 'POST':
          resp = await _http.post(uri, headers: headers, body: encodedBody).timeout(const Duration(seconds: 15));
          break;
        case 'PATCH':
          resp = await _http.patch(uri, headers: headers, body: encodedBody).timeout(const Duration(seconds: 15));
          break;
        case 'PUT':
          resp = await _http.put(uri, headers: headers, body: encodedBody).timeout(const Duration(seconds: 15));
          break;
        case 'DELETE':
          resp = await _http.delete(uri, headers: headers).timeout(const Duration(seconds: 15));
          break;
        default:
          throw UnsupportedError('Unsupported HTTP method: $method');
      }
    } catch (e) {
      throw ApiException(0, 'Unable to reach KPRIT server. Check connection ($e).');
    }

    // Automatic refresh-token rotation on 401
    if (resp.statusCode == 401 && auth && !retried && !path.startsWith('/auth/refresh')) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        return _request(method, path, query: query, body: body, auth: auth, retried: true);
      }
      await storage.clearTokens();
      onUnauthorized?.call();
    }

    dynamic decoded;
    if (resp.body.isNotEmpty) {
      try {
        decoded = jsonDecode(resp.body);
      } catch (_) {
        decoded = resp.body;
      }
    }

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return decoded;
    }

    String msg = 'Request failed (${resp.statusCode})';
    dynamic detail;
    if (decoded is Map<String, dynamic>) {
      detail = decoded['detail'];
      if (detail is String) {
        msg = detail;
      } else if (detail is Map<String, dynamic> && detail['message'] is String) {
        msg = detail['message'] as String;
      } else if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map && first['msg'] is String) {
          msg = first['msg'] as String;
        }
      }
    }
    throw ApiException(resp.statusCode, msg, detail: detail);
  }

  Future<bool> _tryRefresh() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }
    _refreshCompleter = Completer<bool>();
    try {
      final refreshToken = await storage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        _refreshCompleter!.complete(false);
        return false;
      }
      final uri = _buildUri('/auth/refresh', null);
      final resp = await _http.post(
        uri,
        headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      );
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        await storage.saveTokens(
          accessToken: data['access_token'] as String,
          refreshToken: data['refresh_token'] as String,
          sessionId: data['session_id'] as String,
        );
        _refreshCompleter!.complete(true);
        return true;
      }
      _refreshCompleter!.complete(false);
      return false;
    } catch (_) {
      _refreshCompleter!.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }
}
