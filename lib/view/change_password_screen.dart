import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_providers.dart';
import '../theme/app_color.dart';
import '../widget/auth_scaffold.dart';
import '../widget/top_notification.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_old, _new, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    final result = await context.read<AuthProvider>().changePassword(
          oldPassword: _old.text,
          newPassword: _new.text,
          confirmPassword: _confirm.text,
        );
    if (!mounted) return;
    setState(() => _loading = false);
    if (!result.success) {
      TopNotification.error(context, result.message);
      return;
    }
    TopNotification.success(context, 'Password changed successfully');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Use at least 8 characters. Avoid common words and your personal details.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            PasswordField(controller: _old, label: 'Current password'),
            const SizedBox(height: 14),
            PasswordField(
              controller: _new,
              label: 'New password',
              validator: (v) => (v ?? '').length < 8 ? 'Use at least 8 characters' : null,
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _confirm,
              label: 'Confirm new password',
              validator: (v) => v != _new.text ? 'Passwords do not match' : null,
            ),
            const SizedBox(height: 28),
            LoadingButton(label: 'Update password', loading: _loading, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
