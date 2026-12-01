import 'package:intl/intl.dart';

class CurrencyHelper {
  static final NumberFormat _formatter = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp',
    decimalDigits: 0,
  );

  /// Mengubah angka (num, double, int) menjadi format Rupiah standar bulat tanpa desimal, misalnya Rp49.000
  static String formatRupiah(num? amount) {
    if (amount == null) return 'Rp0';
    return _formatter.format(amount.round());
  }
}
