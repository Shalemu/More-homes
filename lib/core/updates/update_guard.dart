import 'package:flutter/material.dart';

import '../../view/update_screen.dart';
import 'version_service.dart';

/// Applies the version policy from the server:
/// * required / maintenance -> replaces the whole stack with [ForceUpdateScreen]
/// * optional -> dismissible sheet (once per published version), see [promptOptional]
class UpdateGuard {
  UpdateGuard._();

  static DateTime? _lastCheck;
  static bool _blocked = false;

  /// Checks the version; returns the result. When it blocks, the blocking
  /// screen has already been shown.
  static Future<VersionCheck> run(NavigatorState navigator) async {
    _lastCheck = DateTime.now();
    final check = await VersionService.check();
    if (check.blocks) {
      if (navigator.mounted) showBlocking(navigator, check);
    } else {
      _blocked = false;
    }
    return check;
  }

  static void showBlocking(NavigatorState navigator, VersionCheck check) {
    if (_blocked) return;
    _blocked = true;
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => ForceUpdateScreen(
          message: check.message,
          storeUrl: check.storeUrl,
          maintenance: check.status == UpdateStatus.maintenance,
          currentVersion: check.currentVersion,
        ),
      ),
      (_) => false,
    );
  }

  /// Shows the optional-update sheet on top of the current screen, unless the
  /// user already dismissed this version.
  static Future<void> promptOptional(NavigatorState navigator, VersionCheck check) async {
    if (check.status != UpdateStatus.optional || await VersionService.wasSkipped(check.latestVersion)) return;
    // Let the screen transition finish first.
    await Future.delayed(const Duration(milliseconds: 900));
    final context = navigator.overlay?.context;
    if (context != null && context.mounted) await showOptionalUpdate(context, check);
  }

  /// Re-check when the app returns to the foreground (at most every 30 min) so
  /// long-running sessions also pick up a new minimum version or maintenance.
  static Future<void> onResume(NavigatorState navigator) async {
    final last = _lastCheck;
    if (_blocked || (last != null && DateTime.now().difference(last) < const Duration(minutes: 30))) return;
    await run(navigator);
  }
}
