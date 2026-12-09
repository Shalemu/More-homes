import 'dart:io';

import 'package:flutter/material.dart';

import '../core/network/api_client.dart';
import '../core/network/api_result.dart';
import '../core/session/session_storage.dart';
import '../models/user_model.dart';
import '../services/auth_services.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _service = AuthService();

  UserModel? _user;
  bool _hasSession = false;
  bool _isLoading = false;

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _hasSession && _user != null;

  /// Restores the session saved on the device (tokens in secure storage).
  Future<void> loadUserFromPrefs() async {
    await SessionStorage.migrateLegacy();
    final refresh = await SessionStorage.refreshToken();
    final user = await SessionStorage.loadUser();
    _hasSession = refresh != null && refresh.isNotEmpty && user != null;
    _user = _hasSession ? UserModel.fromJson(user!) : null;
    notifyListeners();
  }

  /// Refreshes the profile from the server (permissions may have changed).
  /// Returns false when the session is no longer valid.
  Future<bool> refreshProfile() async {
    if (!_hasSession) return false;
    final result = await _service.me();
    if (result.success && result.dataMap != null) {
      await _setUser(UserModel.fromJson(result.dataMap!));
      return true;
    }
    if (result.statusCode == 401) {
      await clearSession();
      return false;
    }
    return true; // offline: keep the cached session
  }

  /// Saves tokens + user from a successful login / OTP verification response.
  Future<void> startSession(ApiResult result) async {
    final json = result.json;
    await SessionStorage.saveTokens(
      access: json['access'].toString(),
      refresh: json['refresh'].toString(),
      expiresInSeconds: json['access_expires_in'] as int?,
    );
    _hasSession = true;
    await _setUser(UserModel.fromJson(result.dataMap ?? const {}));
  }

  Future<ApiResult> updateProfile({
    required String firstName,
    required String lastName,
    required String phone,
    required String email,
    String? location,
    File? profileImage,
  }) async {
    _setLoading(true);
    final result = await _service.updateProfile(
      firstName: firstName,
      lastName: lastName,
      phone: phone,
      email: email,
      location: location ?? _user?.location,
      profileImage: profileImage,
    );
    if (result.success && result.dataMap != null) {
      await _setUser(UserModel.fromJson(result.dataMap!));
    }
    _setLoading(false);
    return result;
  }

  Future<ApiResult> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) =>
      _service.changePassword(oldPassword: oldPassword, newPassword: newPassword, confirmPassword: confirmPassword);

  Future<ApiResult> deleteAccount(String username) async {
    final result = await _service.deleteAccount(username);
    if (result.success) await clearSession();
    return result;
  }

  /// Logs out on the server (blacklists the refresh token) and locally.
  Future<void> logout() async {
    final refresh = await SessionStorage.refreshToken();
    if (refresh != null) {
      // Fire and forget: logging out must work offline too.
      _service.logout(refresh);
    }
    await clearSession();
  }

  Future<void> clearSession() async {
    await SessionStorage.clear();
    _user = null;
    _hasSession = false;
    notifyListeners();
  }

  Future<void> _setUser(UserModel user) async {
    _user = user;
    await SessionStorage.saveUser(user.toJson());
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  /// Wire the API client so an expired session logs the user out.
  void attachTo(ApiClient client) {
    client.onSessionExpired = () {
      if (_hasSession) clearSession();
    };
  }
}
