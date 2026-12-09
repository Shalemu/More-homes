import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/updates/version_service.dart';
import '../theme/app_color.dart';

const _playStore = 'https://play.google.com/store/apps/details?id=com.shadrack.morehomesapp';

/// Blocking screen: the installed version is no longer supported, or the
/// service is under maintenance. The user cannot go back to the app.
class ForceUpdateScreen extends StatefulWidget {
  const ForceUpdateScreen({super.key, this.message, this.storeUrl, this.maintenance = false, this.currentVersion});

  final String? message;
  final String? storeUrl;
  final bool maintenance;
  final String? currentVersion;

  @override
  State<ForceUpdateScreen> createState() => _ForceUpdateScreenState();
}

class _ForceUpdateScreenState extends State<ForceUpdateScreen> {
  bool _checking = false;

  Future<void> _openStore() async {
    final uri = Uri.parse((widget.storeUrl ?? '').isEmpty ? _playStore : widget.storeUrl!);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Maintenance: let the user retry; leaves the screen once the server allows it.
  Future<void> _retry() async {
    setState(() => _checking = true);
    final check = await VersionService.check();
    if (!mounted) return;
    setState(() => _checking = false);
    if (!check.blocks) {
      Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maintenance = widget.maintenance;
    final message = (widget.message ?? '').trim().isNotEmpty
        ? widget.message!
        : maintenance
            ? "We're improving More Homes and will be back shortly. Thank you for your patience."
            : "We've improved More Homes with new features and security updates. Please update to continue.";

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 112,
                  height: 112,
                  decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
                  child: Icon(
                    maintenance ? Icons.engineering_rounded : Icons.system_update_rounded,
                    size: 54,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  maintenance ? 'Under maintenance' : 'Update required',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary, height: 1.5, fontSize: 15),
                ),
                const Spacer(),
                if (maintenance)
                  FilledButton.icon(
                    onPressed: _checking ? null : _retry,
                    icon: _checking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  )
                else
                  FilledButton.icon(
                    onPressed: _openStore,
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Update now'),
                  ),
                const SizedBox(height: 12),
                if (widget.currentVersion != null)
                  Text(
                    'Installed version ${widget.currentVersion}',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Non-blocking prompt for an optional update.
Future<void> showOptionalUpdate(BuildContext context, VersionCheck check) {
  return showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
              child: const Icon(Icons.system_update_rounded, color: AppColors.primary, size: 32),
            ),
            const SizedBox(height: 16),
            Text('Update available', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              check.message.isNotEmpty
                  ? check.message
                  : 'Version ${check.latestVersion} is available with improvements and fixes.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      VersionService.skip(check.latestVersion);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Later'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      launchUrl(
                        Uri.parse(check.storeUrl.isEmpty ? _playStore : check.storeUrl),
                        mode: LaunchMode.externalApplication,
                      );
                    },
                    child: const Text('Update'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
