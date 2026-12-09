import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_services.dart';
import '../widget/auth_scaffold.dart';
import '../widget/phone_field.dart';
import '../widget/top_notification.dart';

/// Two steps: request a reset code by phone, then set a new password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _service = AuthService();

  bool _codeSent = false;
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_phone, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    final result = await _service.requestPasswordResetOtp(PhoneField.full(_phone));
    if (!mounted) return;
    setState(() {
      _loading = false;
      _codeSent = result.success;
    });
    TopNotification.fromResult(context, result, successMessage: 'We sent a reset code to your phone');
  }

  Future<void> _reset() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    final result = await _service.resetPassword(
      phone: PhoneField.full(_phone),
      otp: _code.text.trim(),
      password: _password.text,
      confirmPassword: _confirm.text,
    );
    if (!mounted) return;
    setState(() => _loading = false);
    TopNotification.fromResult(context, result, successMessage: 'Password changed. Sign in with your new password.');
    if (result.success) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: true,
      title: _codeSent ? 'New password' : 'Forgot password',
      subtitle: _codeSent ? 'Enter the code and choose a new password' : "We'll text you a code to reset it",
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PhoneField(controller: _phone),
            if (_codeSent) ...[
              const SizedBox(height: 14),
              TextFormField(
                controller: _code,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                decoration: const InputDecoration(labelText: 'Reset code', prefixIcon: Icon(Icons.pin_outlined)),
                validator: (v) => (v ?? '').length < 4 ? 'Enter the code' : null,
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _password,
                label: 'New password',
                validator: (v) => (v ?? '').length < 8 ? 'Use at least 8 characters' : null,
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _confirm,
                label: 'Confirm password',
                validator: (v) => v != _password.text ? 'Passwords do not match' : null,
              ),
            ],
            const SizedBox(height: 24),
            LoadingButton(
              label: _codeSent ? 'Reset password' : 'Send code',
              loading: _loading,
              onPressed: _codeSent ? _reset : _sendCode,
            ),
            if (_codeSent)
              TextButton(onPressed: _loading ? null : _sendCode, child: const Text('Resend code')),
          ],
        ),
      ),
    );
  }
}
