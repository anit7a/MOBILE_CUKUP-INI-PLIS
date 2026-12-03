import 'package:intl/intl.dart';

class CurrencyHelper {
  static final NumberFormat _formatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp',
    decimalDigits: 0,
  );

  static String formatRupiah(num? amount) {
    if (amount == null) return 'Rp0';
    return _formatter.format(amount.round());
  }
}
