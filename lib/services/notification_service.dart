import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../utils/currency_helper.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._init();
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  NotificationService._init();

  static const String channelId = 'glow_beauty_notifications';
  static const String channelName = 'Glow Beauty Notifikasi';
  static const String channelDesc = 'Notifikasi pesanan dan akun toko kosmetik';

  Future<void> init() async {
    try {
      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      const DarwinInitializationSettings initializationSettingsDarwin =
          DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const InitializationSettings initializationSettings = InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: initializationSettingsDarwin,
        macOS: initializationSettingsDarwin,
      );

      await flutterLocalNotificationsPlugin.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          // Callback saat notifikasi ditekan
        },
      );

      await requestPermissions();
    } catch (e) {
      // Tangani error agar proses inisialisasi tidak memblokir aplikasi
    }
  }

  Future<void> requestPermissions() async {
    try {
      if (Platform.isAndroid) {
        final androidPlugin = flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        if (androidPlugin != null) {
          await androidPlugin.createNotificationChannel(
            const AndroidNotificationChannel(
              channelId,
              channelName,
              description: channelDesc,
              importance: Importance.max,
            ),
          );
          await androidPlugin.requestNotificationsPermission();
        }
      }
    } catch (_) {}
  }

  NotificationDetails _notificationDetails() {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDesc,
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      playSound: true,
      enableVibration: true,
    );

    const DarwinNotificationDetails darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );
  }

  // 1. Notifikasi registrasi berhasil
  Future<void> showRegistrationSuccess(String userName) async {
    try {
      await flutterLocalNotificationsPlugin.show(
        id: 101,
        title: 'Selamat Datang di Glow Beauty Store! ✨',
        body: 'Halo $userName, akun kosmetik Anda berhasil didaftarkan. Nikmati kemudahan belanja produk kecantikan!',
        notificationDetails: _notificationDetails(),
      );
    } catch (_) {}
  }

  // 2. Notifikasi pesanan berhasil dibuat
  Future<void> showOrderSuccess(String orderNumber, double totalAmount) async {
    try {
      await flutterLocalNotificationsPlugin.show(
        id: 201,
        title: 'Pesanan Berhasil Dibuat! 🛍️',
        body: 'Pesanan $orderNumber senilai ${CurrencyHelper.formatRupiah(totalAmount)} berhasil diproses. Terima kasih telah berbelanja!',
        notificationDetails: _notificationDetails(),
      );
    } catch (_) {}
  }

  // 3. Notifikasi perubahan status pesanan
  Future<void> showOrderStatusChanged(String orderNumber, String newStatus) async {
    try {
      final notifId = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await flutterLocalNotificationsPlugin.show(
        id: notifId,
        title: 'Status Pesanan Diperbarui 📦',
        body: 'Pesanan $orderNumber sekarang berstatus: $newStatus.',
        notificationDetails: _notificationDetails(),
      );
    } catch (_) {}
  }

  // 4. Notifikasi pesanan berhasil dikonfirmasi diterima oleh user
  Future<void> showOrderReceivedSuccess(String orderNumber) async {
    try {
      final notifId = (orderNumber.hashCode.abs() % 50000) + 4000;
      await flutterLocalNotificationsPlugin.show(
        id: notifId,
        title: 'Pesanan Berhasil Diterima 🎉',
        body: 'Pesanan $orderNumber telah dikonfirmasi diterima. Terima kasih telah berbelanja di Glow Beauty Store!',
        notificationDetails: _notificationDetails(),
      );
    } catch (_) {}
  }

  // 5. Notifikasi pembayaran berhasil terkonfirmasi
  Future<void> showPaymentSuccess(String orderId) async {
    try {
      final notifId = (orderId.hashCode.abs() % 50000) + 5000;
      await flutterLocalNotificationsPlugin.show(
        id: notifId,
        title: 'Pembayaran Berhasil!',
        body: 'Pembayaran pesanan Anda berhasil dikonfirmasi. Pesanan sedang diproses.',
        notificationDetails: _notificationDetails(),
      );
    } catch (_) {}
  }

  // 6. Notifikasi pembayaran kedaluwarsa
  Future<void> showPaymentExpired(String orderId) async {
    try {
      final notifId = (orderId.hashCode.abs() % 50000) + 6000;
      await flutterLocalNotificationsPlugin.show(
        id: notifId,
        title: 'Pembayaran Kedaluwarsa',
        body: 'Pembayaran pesanan $orderId telah melewati batas waktu.',
        notificationDetails: _notificationDetails(),
      );
    } catch (_) {}
  }
}
