import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

class PaymentService {
  static final PaymentService instance = PaymentService._init();

  PaymentService._init();

  /// Mendapatkan Base URL backend secara dinamis berdasarkan platform
  String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost:3000';
    } else if (Platform.isAndroid) {
      // 10.0.2.2 adalah alias loopback host machine untuk Android Emulator
      return 'http://10.0.2.2:3000';
    } else {
      return 'http://localhost:3000';
    }
  }

  /// Membuat transaksi pembayaran QRIS Midtrans Sandbox via backend
  Future<Map<String, dynamic>> createQrisCharge({
    required String orderId,
    required List<Map<String, dynamic>> items,
    required Map<String, dynamic> customer,
  }) async {
    final uri = Uri.parse('$baseUrl/api/payments/charge-qris');

    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'order_id': orderId,
              'items': items,
              'customer': customer,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode >= 200 && response.statusCode < 300 && data['success'] == true) {
        return data['data'] as Map<String, dynamic>;
      } else {
        throw Exception(data['message'] ?? 'Gagal membuat tagihan QRIS Midtrans');
      }
    } catch (e) {
      throw Exception('Gagal menghubungi server pembayaran: $e');
    }
  }

  /// Memeriksa status transaksi pembayaran ke backend (yang mengecek langsung ke Midtrans)
  Future<Map<String, dynamic>> checkPaymentStatus(String orderId) async {
    final uri = Uri.parse('$baseUrl/api/payments/status/${Uri.encodeComponent(orderId)}');

    try {
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode >= 200 && response.statusCode < 300 && data['success'] == true) {
        return data['data'] as Map<String, dynamic>;
      } else {
        throw Exception(data['message'] ?? 'Gagal mendapatkan status pembayaran');
      }
    } catch (e) {
      throw Exception('Gagal memeriksa status pembayaran: $e');
    }
  }

  /// Membatalkan transaksi pembayaran
  Future<Map<String, dynamic>> cancelPayment(String orderId) async {
    final uri = Uri.parse('$baseUrl/api/payments/cancel/${Uri.encodeComponent(orderId)}');

    try {
      final response = await http
          .post(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      throw Exception('Gagal membatalkan pembayaran: $e');
    }
  }

  /// Memanggil simulasi pelunasan (settlement) lokal jika diperlukan dalam pengujian
  Future<Map<String, dynamic>> simulateSettlement(String orderId) async {
    final uri = Uri.parse('$baseUrl/api/payments/simulate-settlement/${Uri.encodeComponent(orderId)}');

    try {
      final response = await http
          .post(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      throw Exception('Gagal memicu simulasi pembayaran: $e');
    }
  }
}
