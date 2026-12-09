import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_color.dart';

/// Bottom-sheet based dialogs used across the app.
class AppDialog {
  AppDialog._();

  /// Generic confirmation sheet. Resolves to true when confirmed.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmText = 'Confirm',
    String cancelText = 'Cancel',
    IconData icon = Icons.help_outline_rounded,
    bool destructive = false,
  }) async {
    HapticFeedback.selectionClick();
    final color = destructive ? AppColors.danger : AppColors.primary;
    final result = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => _SheetBody(
        icon: icon,
        color: color,
        title: title,
        message: message,
        actions: [
          Expanded(
            child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelText)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: color),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(confirmText),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  /// Informational sheet with a single button.
  static Future<void> info(
    BuildContext context, {
    required String title,
    required String message,
    String buttonText = 'OK',
    IconData icon = Icons.check_circle_rounded,
    Color color = AppColors.success,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => _SheetBody(
        icon: icon,
        color: color,
        title: title,
        message: message,
        actions: [
          Expanded(child: FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(buttonText))),
        ],
      ),
    );
  }

  /// Blocking progress dialog. Close it with `Navigator.pop(context)`.
  static void loading(BuildContext context, {String message = 'Please wait...'}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Dialog(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
                const SizedBox(width: 18),
                Expanded(child: Text(message, style: const TextStyle(fontSize: 15))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Asks for the mobile-money number to push the payment to.
  /// Returns the number in 2557XXXXXXXX format, or null if cancelled.
  static Future<String?> askPaymentPhone(BuildContext context, {String? initial, required String amount}) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _PaymentPhoneSheet(initial: initial, amount: amount),
    );
  }
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    required this.actions,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: color.withValues(alpha: .12), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 24),
            Row(children: actions),
          ],
        ),
      ),
    );
  }
}

class _PaymentPhoneSheet extends StatefulWidget {
  const _PaymentPhoneSheet({this.initial, required this.amount});

  final String? initial;
  final String amount;

  @override
  State<_PaymentPhoneSheet> createState() => _PaymentPhoneSheetState();
}

class _PaymentPhoneSheetState extends State<_PaymentPhoneSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _phone = TextEditingController(text: _local(widget.initial));

  /// "+255712345678" / "255712..." / "0712..." -> "712345678"
  static String _local(String? phone) {
    var digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('255')) digits = digits.substring(3);
    if (digits.startsWith('0')) digits = digits.substring(1);
    return digits;
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, MediaQuery.viewInsetsOf(context).bottom + 24),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pay with mobile money', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'You will receive a prompt on your phone to confirm ${widget.amount}.',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _phone,
              autofocus: true,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
              decoration: const InputDecoration(
                labelText: 'Phone number',
                hintText: '7XXXXXXXX',
                prefixText: '+255 ',
                prefixIcon: Icon(Icons.phone_iphone_rounded),
              ),
              validator: (v) =>
                  RegExp(r'^[67]\d{8}$').hasMatch(v ?? '') ? null : 'Enter a valid number, e.g. 712345678',
            ),
            const SizedBox(height: 8),
            const Text(
              'M-Pesa, Tigo Pesa, Airtel Money and HaloPesa are supported.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              icon: const Icon(Icons.lock_rounded, size: 18),
              label: const Text('Pay now'),
              onPressed: () {
                if (_form.currentState!.validate()) Navigator.pop(context, '255${_phone.text}');
              },
            ),
          ],
        ),
      ),
    );
  }
}
