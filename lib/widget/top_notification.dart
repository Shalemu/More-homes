import 'package:flutter/material.dart';

import '../core/network/api_result.dart';
import '../theme/app_color.dart';

/// Toast shown at the top of the screen. Only one is visible at a time.
class TopNotification {
  TopNotification._();

  static OverlayEntry? _current;

  static void show(
    BuildContext context, {
    required String? message,
    required Color color,
    IconData icon = Icons.info_outline,
    int seconds = 3,
  }) {
    final text = (message == null || message.trim().isEmpty) ? 'Something went wrong' : message;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _current?.remove();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 10,
        left: 16,
        right: 16,
        child: _NotificationCard(message: text, color: color, icon: icon),
      ),
    );
    _current = entry;
    overlay.insert(entry);

    Future.delayed(Duration(seconds: seconds), () {
      if (_current == entry) {
        entry.remove();
        _current = null;
      }
    });
  }

  static void success(BuildContext context, String? message) =>
      show(context, message: message, color: AppColors.success, icon: Icons.check_circle_rounded);

  static void error(BuildContext context, String? message) =>
      show(context, message: message, color: AppColors.danger, icon: Icons.error_rounded, seconds: 4);

  static void info(BuildContext context, String? message) =>
      show(context, message: message, color: AppColors.textPrimary, icon: Icons.info_rounded);

  /// Shows the server message as success or error.
  static void fromResult(BuildContext context, ApiResult result, {String? successMessage}) {
    if (result.success) {
      success(context, successMessage ?? result.message);
    } else {
      error(context, result.message);
    }
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.message, required this.color, required this.icon});

  final String message;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) =>
          Opacity(opacity: v, child: Transform.translate(offset: Offset(0, -20 * (1 - v)), child: child)),
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6))],
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
