import 'package:intl/intl.dart';

class Fmt {
  Fmt._();

  static final _money = NumberFormat('#,##0', 'en_US');
  static final _compact = NumberFormat.compact(locale: 'en_US');

  static double toDouble(Object? value) => double.tryParse(value?.toString() ?? '') ?? 0;

  /// "TZS 1,250,000"
  static String money(Object? value, {String currency = 'TZS'}) => '$currency ${_money.format(toDouble(value))}';

  /// "1.2M"
  static String compact(Object? value) => _compact.format(toDouble(value));

  static String date(DateTime? d) => d == null ? '-' : DateFormat('dd MMM yyyy').format(d.toLocal());

  static String dateTime(DateTime? d) => d == null ? '-' : DateFormat('dd MMM yyyy, HH:mm').format(d.toLocal());

  /// The price suffix used for rentals.
  static String period(String category) {
    switch (category.toLowerCase()) {
      case 'rent':
        return '/month';
      case 'short stay':
        return '/night';
      default:
        return '';
    }
  }
}
