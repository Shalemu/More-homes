import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_providers.dart';
import '../services/auth_services.dart';
import '../theme/app_color.dart';
import '../widget/auth_scaffold.dart';
import '../widget/top_notification.dart';
import 'home_screen.dart';

/// Verifies the phone number of a new / unverified account.
class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.phone});

  final String phone;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  final _service = AuthService();
  bool _loading = false;
  int _cooldown = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _verify() async {
    if (_code.text.length < 4) {
      TopNotification.error(context, 'Enter the code sent to your phone');
      return;
    }
    setState(() => _loading = true);
    final result = await _service.verifyOtp(widget.phone, _code.text);
    if (!mounted) return;
    setState(() => _loading = false);

    if (!result.success || result.json['access'] == null) {
      TopNotification.error(context, result.message);
      return;
    }
    await context.read<AuthProvider>().startSession(result);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const HomeScreen()), (_) => false);
  }

  Future<void> _resend() async {
    final result = await _service.requestOtp(widget.phone);
    if (!mounted) return;
    TopNotification.fromResult(context, result, successMessage: 'A new code has been sent');
    if (result.success) _startCooldown();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: true,
      title: 'Verify your phone',
      subtitle: 'Enter the code we sent to ${widget.phone}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 28, letterSpacing: 12, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(counterText: '', hintText: '••••••'),
            onSubmitted: (_) => _verify(),
          ),
          const SizedBox(height: 20),
          LoadingButton(label: 'Verify', loading: _loading, onPressed: _verify),
          const SizedBox(height: 12),
          Center(
            child: _cooldown > 0
                ? Text('Resend code in ${_cooldown}s', style: const TextStyle(color: AppColors.textSecondary))
                : TextButton(onPressed: _resend, child: const Text('Resend code')),
          ),
        ],
      ),
    );
  }
}
