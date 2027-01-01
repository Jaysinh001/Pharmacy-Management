import 'package:intl/intl.dart';

class Formatters {
  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final DateFormat _dateTime = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _dateOnly = DateFormat('dd MMM yyyy');
  static final DateFormat _monthKey = DateFormat('yyyy-MM');

  static String currency(num? value) {
    if (value == null) return '—';
    return _inr.format(value);
  }

  static String dateTime(DateTime? dt) {
    if (dt == null) return '—';
    return _dateTime.format(dt.toLocal());
  }

  static String dateOnly(DateTime? dt) {
    if (dt == null) return '—';
    return _dateOnly.format(dt.toLocal());
  }

  static String monthKey(DateTime dt) => _monthKey.format(dt);

  static String csvCell(Object? value) {
    final raw = value?.toString() ?? '';
    if (raw.contains(',') || raw.contains('"') || raw.contains('\n')) {
      return '"${raw.replaceAll('"', '""')}"';
    }
    return raw;
  }
}
