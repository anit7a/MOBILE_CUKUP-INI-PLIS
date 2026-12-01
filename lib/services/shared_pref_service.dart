import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefService {
  static const String _keyIsLoggedIn = 'is_logged_in';
  static const String _keyUserId = 'user_id';
  static const String _keyUserName = 'user_name';
  static const String _keyUserEmail = 'user_email';

  // Menyimpan status login dan ID pengguna
  static Future<void> saveLoginSession({
    required int userId,
    required String name,
    required String email,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsLoggedIn, true);
    await prefs.setInt(_keyUserId, userId);
    await prefs.setString(_keyUserName, name);
    await prefs.setString(_keyUserEmail, email);
  }

  // Memeriksa status login saat aplikasi dibuka
  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsLoggedIn) ?? false;
  }

  // Mengambil user ID yang sedang aktif login
  static Future<int?> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyUserId);
  }

  // Mengambil nama pengguna yang sedang login
  static Future<String?> getUserName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserName);
  }

  // Mengambil email pengguna yang sedang login
  static Future<String?> getUserEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserEmail);
  }

  // Menghapus sesi ketika logout
  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyIsLoggedIn);
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyUserName);
    await prefs.remove(_keyUserEmail);
  }

  // Menyimpan path foto profil pengguna berdasarkan userId
  static Future<void> saveProfilePhotoPath(int userId, String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('profile_photo_$userId', path);
  }

  // Mengambil path foto profil pengguna berdasarkan userId
  static Future<String?> getProfilePhotoPath(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('profile_photo_$userId');
  }

  // Menghapus path foto profil pengguna berdasarkan userId
  static Future<void> removeProfilePhotoPath(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('profile_photo_$userId');
  }
}
