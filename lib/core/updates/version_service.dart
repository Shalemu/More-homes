import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/backend_apis.dart';

enum UpdateStatus { upToDate, optional, required, maintenance }

class VersionCheck {
  final UpdateStatus status;
  final String currentVersion;
  final String latestVersion;
  final String message;
  final String storeUrl;

  const VersionCheck({
    required this.status,
    required this.currentVersion,
    this.latestVersion = '',
    this.message = '',
    this.storeUrl = '',
  });

  bool get blocks => status == UpdateStatus.required || status == UpdateStatus.maintenance;
}

/// Reads the version policy set in Django admin and decides whether this
/// build may run. Fails open: if the server can't be reached the app runs.
class VersionService {
  VersionService._();

  static const _skippedKey = 'skipped_update_version';
  static const _defaultStoreUrl = 'https://play.google.com/store/apps/details?id=com.shadrack.morehomesapp';

  static Future<VersionCheck> check() async {
    final info = await PackageInfo.fromPlatform();
    final current = info.version;
    try {
      final uri = Uri.parse(ApiConstants.appVersionConfig).replace(queryParameters: {
        'version': current,
        'platform': Platform.isIOS ? 'ios' : 'android',
      });
      final res = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return VersionCheck(status: UpdateStatus.upToDate, currentVersion: current);
      final json = jsonDecode(res.body) as Map<String, dynamic>;

      final storeUrl = (json['store_url'] ??
              (Platform.isIOS ? json['apple_apk_url'] : json['android_apk_url']) ??
              '')
          .toString();
      return VersionCheck(
        status: _status(json, current),
        currentVersion: current,
        latestVersion: (json['latest_version'] ?? '').toString(),
        message: (json['message'] ?? '').toString(),
        storeUrl: storeUrl.isEmpty ? _defaultStoreUrl : storeUrl,
      );
    } catch (e) {
      debugPrint('Version check failed: $e');
      return VersionCheck(status: UpdateStatus.upToDate, currentVersion: current);
    }
  }

  /// Uses the server's decision when present, otherwise compares locally
  /// (servers that don't send `status` yet).
  static UpdateStatus _status(Map<String, dynamic> json, String current) {
    switch (json['status']) {
      case 'maintenance':
        return UpdateStatus.maintenance;
      case 'required':
        return UpdateStatus.required;
      case 'optional':
        return UpdateStatus.optional;
      case 'up_to_date':
        return UpdateStatus.upToDate;
    }
    if (json['maintenance'] == true) return UpdateStatus.maintenance;
    final minimum = (json['minimum_version'] ?? '').toString();
    final latest = (json['latest_version'] ?? '').toString();
    if (minimum.isNotEmpty && compare(current, minimum) < 0) return UpdateStatus.required;
    if (latest.isNotEmpty && compare(current, latest) < 0) {
      return json['force_update'] == true ? UpdateStatus.required : UpdateStatus.optional;
    }
    return UpdateStatus.upToDate;
  }

  /// Numeric comparison of "1.2.3" style versions (build suffix ignored).
  static int compare(String a, String b) {
    List<int> parts(String v) {
      final p = v.split('+').first.split(RegExp(r'[.\-]')).map((e) => int.tryParse(e) ?? 0).toList();
      while (p.length < 3) {
        p.add(0);
      }
      return p.take(3).toList();
    }

    final x = parts(a), y = parts(b);
    for (var i = 0; i < 3; i++) {
      if (x[i] != y[i]) return x[i].compareTo(y[i]);
    }
    return 0;
  }

  /// Optional updates can be dismissed once per published version.
  static Future<bool> wasSkipped(String latest) async =>
      (await SharedPreferences.getInstance()).getString(_skippedKey) == latest;

  static Future<void> skip(String latest) async =>
      (await SharedPreferences.getInstance()).setString(_skippedKey, latest);
}
