import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../services/auth_services.dart';
import '../theme/app_color.dart';
import '../widget/auth_scaffold.dart';
import '../widget/phone_field.dart';
import '../widget/top_notification.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _location = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _service = AuthService();

  List<Map<String, dynamic>> _roles = [];
  int? _roleId;
  bool _rolesLoading = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadRoles();
  }

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _email, _phone, _location, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadRoles() async {
    final roles = await _service.getRoles();
    if (!mounted) return;
    setState(() {
      _roles = roles;
      _rolesLoading = false;
      if (_roles.isNotEmpty) _roleId ??= _roles.first['id'] as int?;
    });
  }

  String _roleLabel(String name) {
    switch (name.toLowerCase()) {
      case 'customer':
        return "I'm looking for a home";
      case 'owner':
        return 'I own properties';
      case 'broker':
        return "I'm a broker / agent";
      default:
        return name[0].toUpperCase() + name.substring(1);
    }
  }

  IconData _roleIcon(String name) {
    switch (name.toLowerCase()) {
      case 'customer':
        return Icons.search_rounded;
      case 'owner':
        return Icons.home_work_rounded;
      case 'broker':
        return Icons.handshake_rounded;
      default:
        return Icons.person_rounded;
    }
  }

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    if (_roleId == null) {
      TopNotification.error(context, 'Choose how you will use More Homes');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);

    final result = await _service.register(UserModel(
      uuid: '',
      firstName: _firstName.text.trim(),
      lastName: _lastName.text.trim(),
      phone: PhoneField.full(_phone),
      email: _email.text.trim().toLowerCase(),
      location: _location.text.trim(),
      password: _password.text,
      groups: [_roleId!],
    ));
    if (!mounted) return;
    setState(() => _loading = false);

    if (!result.success) {
      TopNotification.error(context, result.message);
      return;
    }
    TopNotification.success(context, 'Account created. Sign in to verify your phone.');
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: true,
      title: 'Create account',
      subtitle: 'Join More Homes in less than a minute',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('I want to', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 10),
            if (_rolesLoading)
              const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
            else if (_roles.isEmpty)
              TextButton.icon(
                onPressed: () {
                  setState(() => _rolesLoading = true);
                  _loadRoles();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Could not load account types. Retry'),
              )
            else
              ..._roles.map((role) {
                final selected = role['id'] == _roleId;
                final name = role['name'].toString();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _roleId = role['id'] as int?),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primarySoft : AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: 1.4),
                      ),
                      child: Row(
                        children: [
                          Icon(_roleIcon(name), color: selected ? AppColors.primary : AppColors.textSecondary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(_roleLabel(name), style: const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          Icon(
                            selected ? Icons.radio_button_checked : Icons.radio_button_off,
                            color: selected ? AppColors.primary : AppColors.border,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _firstName,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'First name'),
                    validator: (v) => requiredField(v, 'First name'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _lastName,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Last name'),
                    validator: (v) => requiredField(v, 'Last name'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
              validator: emailValidator,
            ),
            const SizedBox(height: 14),
            PhoneField(controller: _phone, textInputAction: TextInputAction.next),
            const SizedBox(height: 14),
            TextFormField(
              controller: _location,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'City / area',
                prefixIcon: Icon(Icons.location_city_outlined),
              ),
              validator: (v) => requiredField(v, 'Location'),
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _password,
              textInputAction: TextInputAction.next,
              validator: (v) => (v ?? '').length < 8 ? 'Use at least 8 characters' : null,
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _confirm,
              label: 'Confirm password',
              textInputAction: TextInputAction.done,
              validator: (v) => v != _password.text ? 'Passwords do not match' : null,
            ),
            const SizedBox(height: 24),
            LoadingButton(label: 'Create account', loading: _loading, onPressed: _register),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Already have an account?', style: TextStyle(color: AppColors.textSecondary)),
                TextButton(
                  onPressed: () => Navigator.maybePop(context),
                  child: const Text('Sign in', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
