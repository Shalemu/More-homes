import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../config/backend_apis.dart';
import '../session/session_storage.dart';
import 'api_result.dart';

/// Single HTTP entry point for the app.
///
/// * attaches the bearer token,
/// * refreshes an expired access token once (concurrent callers share the
///   same refresh request) and retries,
/// * parses every response into the backend's standard envelope ([ApiResult]),
/// * never throws: network failures become `ApiResult.network(...)`.
class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  static const _timeout = Duration(seconds: 30);
  static const _uploadTimeout = Duration(minutes: 3);

  final http.Client _http = http.Client();
  Future<bool>? _refreshing;

  /// Called when the session can no longer be refreshed (user must log in).
  VoidCallback? onSessionExpired;

  // ---------------------------------------------------------------- verbs

  Future<ApiResult> get(String url, {Map<String, dynamic>? query, bool auth = true}) =>
      _send(() async => http.Request('GET', _uri(url, query)), auth: auth);

  Future<ApiResult> post(String url, {Object? body, bool auth = true}) =>
      _send(() async => _jsonRequest('POST', url, body), auth: auth);

  Future<ApiResult> put(String url, {Object? body, bool auth = true}) =>
      _send(() async => _jsonRequest('PUT', url, body), auth: auth);

  Future<ApiResult> delete(String url, {Object? body, bool auth = true}) =>
      _send(() async => _jsonRequest('DELETE', url, body), auth: auth);

  /// multipart/form-data upload. [files] maps a field name to one or more files.
  Future<ApiResult> multipart(
    String method,
    String url, {
    Map<String, String> fields = const {},
    Map<String, List<File>> files = const {},
    bool auth = true,
  }) {
    return _send(() async {
      final req = http.MultipartRequest(method, Uri.parse(url))..fields.addAll(fields);
      for (final entry in files.entries) {
        for (final file in entry.value) {
          req.files.add(await http.MultipartFile.fromPath(entry.key, file.path));
        }
      }
      return req;
    }, auth: auth, timeout: _uploadTimeout);
  }

  /// Fetches one page of a paginated list endpoint.
  Future<PageResult<T>> page<T>(
    String url,
    T Function(Map<String, dynamic>) parse, {
    int page = 1,
    int pageSize = 20,
    Map<String, dynamic>? query,
    bool auth = true,
  }) async {
    final result = await get(url, query: {...?query, 'page': page, 'page_size': pageSize}, auth: auth);
    final items = <T>[];
    if (result.success) {
      for (final json in result.dataList) {
        try {
          items.add(parse(json));
        } catch (e) {
          debugPrint('Skipping item that failed to parse: $e');
        }
      }
    }
    return PageResult(items, result.pagination, result);
  }

  // ------------------------------------------------------------- internals

  Uri _uri(String url, Map<String, dynamic>? query) {
    final uri = Uri.parse(url);
    if (query == null || query.isEmpty) return uri;
    final params = <String, String>{...uri.queryParameters};
    query.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) params[key] = value.toString();
    });
    return uri.replace(queryParameters: params);
  }

  http.Request _jsonRequest(String method, String url, Object? body) {
    final req = http.Request(method, Uri.parse(url));
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    return req;
  }

  Future<ApiResult> _send(
    Future<http.BaseRequest> Function() build, {
    required bool auth,
    Duration timeout = _timeout,
    bool retried = false,
  }) async {
    try {
      if (auth) await _ensureFreshToken();

      final request = await build();
      request.headers['Accept'] = 'application/json';
      if (auth) {
        final token = await SessionStorage.accessToken();
        if (token != null) request.headers['Authorization'] = 'Bearer $token';
      }

      final streamed = await _http.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed);
      final result = ApiResult.fromResponse(response.statusCode, _decode(response));

      if (kDebugMode) {
        debugPrint('[api] ${request.method} ${request.url.path} -> ${response.statusCode}');
      }

      if (response.statusCode == 401 && auth && !retried) {
        if (await _refresh()) {
          return _send(build, auth: auth, timeout: timeout, retried: true);
        }
        onSessionExpired?.call();
      }

      return result;
    } on TimeoutException {
      return ApiResult.network('The server is taking too long. Please try again.');
    } on SocketException {
      return ApiResult.network('No internet connection. Check your network and try again.');
    } on http.ClientException {
      return ApiResult.network('Could not reach the server. Please try again.');
    } catch (e) {
      debugPrint('[api] unexpected error: $e');
      return ApiResult.network('Something went wrong. Please try again.');
    }
  }

  dynamic _decode(http.Response response) {
    if (response.body.isEmpty) return <String, dynamic>{};
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      // HTML error page from a proxy etc.
      return <String, dynamic>{'detail': 'Unexpected server response (${response.statusCode}).'};
    }
  }

  Future<void> _ensureFreshToken() async {
    final expiry = await SessionStorage.accessExpiry();
    if (expiry != null && DateTime.now().isAfter(expiry)) {
      await _refresh();
    }
  }

  /// Exchanges the refresh token for a new pair. Concurrent callers wait on
  /// the same request so a rotated refresh token is never used twice.
  Future<bool> _refresh() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    final refresh = await SessionStorage.refreshToken();
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final response = await _http
          .post(
            Uri.parse(ApiConstants.tokenRefresh),
            headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
            body: jsonEncode({'refresh': refresh}),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) {
        // Only a definitive rejection ends the session; network errors don't.
        if (response.statusCode == 401 || response.statusCode == 400) {
          await SessionStorage.clear();
        }
        return false;
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'] is Map<String, dynamic> ? body['data'] as Map<String, dynamic> : body;
      final access = (data['access'] ?? body['access'])?.toString();
      if (access == null) return false;
      await SessionStorage.saveTokens(
        access: access,
        refresh: (data['refresh'] ?? body['refresh'] ?? refresh).toString(),
        expiresInSeconds: (data['access_expires_in'] ?? body['access_expires_in']) as int?,
      );
      return true;
    } catch (e) {
      debugPrint('[api] token refresh failed: $e');
      return false;
    }
  }
}
