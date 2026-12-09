import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_color.dart';

/// Network image with disk cache, shimmer-free placeholder and a fallback.
class AppImage extends StatelessWidget {
  const AppImage(this.url, {super.key, this.fit = BoxFit.cover, this.width, this.height, this.radius = 0, this.icon});

  final String? url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final double radius;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: AppColors.primarySoft,
      alignment: Alignment.center,
      child: Icon(icon ?? Icons.home_work_outlined, color: AppColors.primary.withValues(alpha: .45), size: 32),
    );

    Widget child;
    if (url == null || url!.isEmpty) {
      child = placeholder;
    } else {
      // Decode at display size to keep memory low in long lists.
      final dpr = MediaQuery.devicePixelRatioOf(context);
      child = CachedNetworkImage(
        imageUrl: url!,
        width: width,
        height: height,
        fit: fit,
        memCacheWidth: width != null && width!.isFinite ? (width! * dpr).round() : null,
        fadeInDuration: const Duration(milliseconds: 200),
        placeholder: (_, _) => Container(width: width, height: height, color: const Color(0xFFEFF3F2)),
        errorWidget: (_, _, _) => placeholder,
      );
    }

    return radius > 0 ? ClipRRect(borderRadius: BorderRadius.circular(radius), child: child) : child;
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, this.url, required this.initials, this.size = 44});

  final String? url;
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: url != null && url!.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => _fallback(),
                placeholder: (_, _) => _fallback(),
              )
            : _fallback(),
      ),
    );
  }

  Widget _fallback() => Container(
        color: AppColors.primarySoft,
        alignment: Alignment.center,
        child: Text(
          initials,
          style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: size * .36),
        ),
      );
}
