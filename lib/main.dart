import 'package:flutter/material.dart';
import 'database/db_helper.dart';
import 'screens/splash_screen.dart';
import 'services/notification_service.dart';
import 'utils/app_colors.dart';

void main() async {
  // Pastikan binding framework Flutter terinisialisasi
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi database platform sesuai target (Android native, Web, Desktop)
  DBHelper.initPlatformDatabase();

  // Jalankan runApp segera agar SplashScreen langsung tampil
  runApp(const GlowBeautyApp());

  // Inisialisasi service pendukung (Notifikasi) secara asynchronous
  _initializeBackgroundServices();
}

Future<void> _initializeBackgroundServices() async {
  try {
    await NotificationService.instance.init();
  } catch (_) {}
}

class GlowBeautyApp extends StatelessWidget {
  const GlowBeautyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Glow Beauty Store',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.light(
          primary: AppColors.primary,
          secondary: AppColors.accent,
          surface: AppColors.surface,
          error: AppColors.error,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          elevation: 0.5,
          centerTitle: false,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
