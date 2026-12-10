import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tokens live in the platform keystore (Keychain / Android Keystore), never in
/// plain SharedPreferences. Non-sensitive data (cached profile) stays in prefs.
class SessionStorage {
  SessionStorage._();

  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  static const _expiryKey = 'access_expiry';
  static const _userKey = 'user';

  static Future<void> saveTokens({
    required String access,
    required String refresh,
    int? expiresInSeconds,
  }) async {
    final expiry = DateTime.now()
        .add(Duration(seconds: (expiresInSeconds ?? 3000) - 30))
        .millisecondsSinceEpoch;
    await _secure.write(key: _accessKey, value: access);
    await _secure.write(key: _refreshKey, value: refresh);
    await _secure.write(key: _expiryKey, value: expiry.toString());
  }

  static Future<String?> accessToken() => _safeRead(_accessKey);

  static Future<String?> refreshToken() => _safeRead(_refreshKey);

  static Future<DateTime?> accessExpiry() async {
    final raw = await _safeRead(_expiryKey);
    final ms = int.tryParse(raw ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  static Future<void> saveUser(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(user));
  }

  static Future<Map<String, dynamic>?> loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_userKey);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Removes the session only; app preferences (language, favourites,
  /// onboarding flag) are kept.
  static Future<void> clear() async {
    try {
      await _secure.delete(key: _accessKey);
      await _secure.delete(key: _refreshKey);
      await _secure.delete(key: _expiryKey);
    } catch (e) {
      debugPrint('SessionStorage.clear: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
    // Legacy keys written by older app versions (tokens in plain prefs).
    for (final key in ['access', 'refresh', 'expiry', 'access_token', 'refresh_token']) {
      await prefs.remove(key);
    }
  }

  /// One-time migration of tokens stored in SharedPreferences by older versions.
  static Future<void> migrateLegacy() async {
    final prefs = await SharedPreferences.getInstance();
    final access = prefs.getString('access');
    final refresh = prefs.getString('refresh');
    if (access != null && refresh != null && await accessToken() == null) {
      await saveTokens(access: access, refresh: refresh, expiresInSeconds: 0);
    }
    for (final key in ['access', 'refresh', 'expiry', 'access_token', 'refresh_token']) {
      await prefs.remove(key);
    }
  }

  static Future<String?> _safeRead(String key) async {
    try {
      return await _secure.read(key: key);
    } catch (e) {
      // Keystore can be invalidated (e.g. device restored); treat as logged out.
      debugPrint('SessionStorage read failed for $key: $e');
      return null;
    }
  }
}
