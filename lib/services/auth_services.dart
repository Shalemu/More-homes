import 'dart:io';

import '../config/backend_apis.dart';
import '../core/network/api_client.dart';
import '../core/network/api_result.dart';
import '../models/user_model.dart';

class AuthService {
  final ApiClient _api = ApiClient.instance;

  /// 200 -> logged in (tokens at top level), 202 -> OTP required.
  Future<ApiResult> login(String username, String password) =>
      _api.post(ApiConstants.login, body: {'username': username.trim(), 'password': password}, auth: false);

  Future<ApiResult> verifyOtp(String phone, String otp) =>
      _api.post(ApiConstants.otpVerify, body: {'phone': phone, 'otp': otp}, auth: false);

  Future<ApiResult> requestOtp(String phone) =>
      _api.post(ApiConstants.otpRequest, body: {'phone': phone}, auth: false);

  Future<ApiResult> requestPasswordResetOtp(String phone) =>
      _api.post(ApiConstants.otpRequestForPassword, body: {'phone': phone}, auth: false);

  Future<ApiResult> resetPassword({
    required String phone,
    required String otp,
    required String password,
    required String confirmPassword,
  }) =>
      _api.post(ApiConstants.resetPassword,
          body: {'phone': phone, 'otp': otp, 'password': password, 'confirm_password': confirmPassword},
          auth: false);

  Future<ApiResult> register(UserModel user) =>
      _api.post(ApiConstants.registration, body: user.toRegisterJson(), auth: false);

  Future<List<Map<String, dynamic>>> getRoles() async {
    final result = await _api.get(ApiConstants.roles, auth: false);
    return result.dataList.map((r) => {'id': r['id'], 'name': r['name']}).toList();
  }

  Future<ApiResult> me() => _api.get(ApiConstants.me);

  Future<ApiResult> logout(String refresh) => _api.post(ApiConstants.logout, body: {'refresh': refresh}, auth: false);

  Future<ApiResult> updateProfile({
    required String firstName,
    required String lastName,
    required String phone,
    required String email,
    String? location,
    File? profileImage,
  }) {
    return _api.multipart(
      'PATCH',
      ApiConstants.updateProfile,
      fields: {
        'first_name': firstName,
        'last_name': lastName,
        'phone': phone,
        'email': email,
        'location': ?location,
      },
      files: {
        'profile_image': [?profileImage],
      },
    );
  }

  Future<ApiResult> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) =>
      _api.post(ApiConstants.changePassword, body: {
        'old_password': oldPassword,
        'password': newPassword,
        'confirm_password': confirmPassword,
      });

  /// The backend asks the user to retype their username (their email) to confirm.
  Future<ApiResult> deleteAccount(String username) =>
      _api.post(ApiConstants.deleteAccount, body: {'username': username.trim()});
}
