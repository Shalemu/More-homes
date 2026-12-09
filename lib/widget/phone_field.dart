import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Tanzanian phone number input. The controller holds the 9 local digits;
/// use [PhoneField.full] to get "+255XXXXXXXXX".
class PhoneField extends StatelessWidget {
  const PhoneField({super.key, required this.controller, this.label = 'Phone number', this.textInputAction});

  final TextEditingController controller;
  final String label;
  final TextInputAction? textInputAction;

  static String full(TextEditingController c) => '+255${c.text.trim()}';

  /// "+255712345678" / "0712345678" -> "712345678"
  static String local(String? phone) {
    var digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('255')) digits = digits.substring(3);
    if (digits.startsWith('0')) digits = digits.substring(1);
    return digits;
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.phone,
      textInputAction: textInputAction,
      autofillHints: const [AutofillHints.telephoneNumberNational],
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
      decoration: InputDecoration(
        labelText: label,
        hintText: '7XXXXXXXX',
        prefixText: '+255 ',
        prefixIcon: const Icon(Icons.phone_outlined),
      ),
      validator: (v) => RegExp(r'^\d{9}$').hasMatch(v ?? '') ? null : 'Enter 9 digits, e.g. 712345678',
    );
  }
}
