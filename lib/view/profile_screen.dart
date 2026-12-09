import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_dialog.dart';
import '../main.dart' show signOut;
import '../providers/auth_providers.dart';
import '../theme/app_color.dart';
import '../utils/permissions.dart';
import '../widget/app_image.dart';
import '../widget/top_notification.dart';
import 'about_app_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';
import 'help_support_screen.dart';
import 'invoices_screen.dart';
import 'language_screen.dart';
import 'my_properties_screen.dart';
import 'plans_screen.dart';
import 'privacy_policy_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  Future<void> _logout(BuildContext context) async {
    final ok = await AppDialog.confirm(
      context,
      title: 'Log out?',
      message: 'You will need to sign in again to contact owners.',
      confirmText: 'Log out',
      icon: Icons.logout_rounded,
      destructive: true,
    );
    if (ok && context.mounted) await signOut(context);
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final ok = await AppDialog.confirm(
      context,
      title: 'Delete your account?',
      message: 'Your profile and listings will be removed permanently. This cannot be undone.',
      confirmText: 'Delete account',
      icon: Icons.warning_amber_rounded,
      destructive: true,
    );
    if (!ok || !context.mounted) return;

    // The server asks for the username (email) to confirm.
    final result = await auth.deleteAccount(auth.user?.email ?? '');
    if (!context.mounted) return;
    if (result.success) {
      TopNotification.success(context, 'Your account has been deleted');
      await signOut(context, callServer: false);
    } else {
      TopNotification.error(context, result.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink();
    final isOwner = user.isOwner;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 24, 20, 28),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: UserAvatar(url: user.profilePictureUrl, initials: user.initials, size: 72),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.fullName,
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(user.email, style: TextStyle(color: Colors.white.withValues(alpha: .85))),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          user.roleLabel,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit profile',
                  onPressed: () => _push(context, const EditProfileScreen()),
                  icon: const Icon(Icons.edit_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
          _Group(
            title: 'Account',
            children: [
              _Item(Icons.person_outline_rounded, 'Personal information',
                  onTap: () => _push(context, const EditProfileScreen())),
              _Item(Icons.lock_outline_rounded, 'Change password',
                  onTap: () => _push(context, const ChangePasswordScreen())),
              if (isOwner)
                _Item(Icons.home_work_outlined, 'My listings',
                    onTap: () => _push(context, const MyPropertiesScreen(standalone: true))),
            ],
          ),
          _Group(
            title: 'Subscription',
            children: [
              _Item(Icons.workspace_premium_outlined, 'Plans',
                  onTap: () => _push(context, const PlansScreen(standalone: true))),
              _Item(Icons.receipt_long_outlined, 'Invoices & payments',
                  onTap: () => _push(context, const InvoicesScreen())),
            ],
          ),
          _Group(
            title: 'App',
            children: [
              _Item(Icons.language_rounded, 'Language', onTap: () => _push(context, const LanguageScreen())),
              _Item(Icons.help_outline_rounded, 'Help & support',
                  onTap: () => _push(context, const HelpSupportScreen())),
              _Item(Icons.privacy_tip_outlined, 'Privacy policy',
                  onTap: () => _push(context, const PrivacyPolicyScreen())),
              _Item(Icons.info_outline_rounded, 'About More Homes',
                  onTap: () => _push(context, const AboutAppScreen())),
            ],
          ),
          _Group(
            children: [
              _Item(Icons.logout_rounded, 'Log out', color: AppColors.danger, onTap: () => _logout(context)),
              _Item(Icons.delete_forever_outlined, 'Delete account',
                  color: AppColors.danger, onTap: () => _deleteAccount(context)),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(
                title!.toUpperCase(),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .8,
                ),
              ),
            ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const Divider(indent: 56),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.icon, this.label, {required this.onTap, this.color});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: color ?? AppColors.primary),
      title: Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
      trailing: color == null ? const Icon(Icons.chevron_right_rounded) : null,
    );
  }
}
