import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/product_model.dart';
import '../database/db_helper.dart';

class ApiService {
  static const String baseUrl = 'https://dummyjson.com/products';

  // Mengambil seluruh 13 produk kosmetik/parfum/body-care dari DummyJSON API
  static Future<List<ProductModel>> getAllCosmeticApiProducts() async {
    try {
      final results = await Future.wait([
        getProductsByCategory('beauty'),
        getProductsByCategory('fragrances'),
        getProductsByCategory('skin-care'),
      ]);
      final List<ProductModel> combined = [];
      for (final list in results) {
        combined.addAll(list);
      }
      if (combined.isNotEmpty) {
        try {
          await DBHelper.instance.saveProductsCache(combined);
        } catch (_) {}
        return combined;
      }
    } catch (_) {}

    final cached = await DBHelper.instance.getCachedProducts();
    return cached.where((p) => p.id < 1000).toList();
  }

  // 1. GET https://dummyjson.com/products/category/beauty
  // Mengambil daftar produk kategori beauty (kosmetik)
  static Future<List<ProductModel>> getBeautyProducts() async {
    final url = Uri.parse('$baseUrl/category/beauty');
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> productsJson = data['products'] ?? [];
        final products = productsJson.map((json) => ProductModel.fromJson(json)).toList();

        // Simpan ke cache SQLite untuk antisipasi offline mode
        try {
          await DBHelper.instance.saveProductsCache(products);
        } catch (_) {}

        return products;
      } else {
        throw Exception('Gagal memuat produk kosmetik. Kode status: ${response.statusCode}');
      }
    } on SocketException {
      // Jika offline, coba ambil dari cache SQLite
      final cached = await DBHelper.instance.getCachedProducts();
      if (cached.isNotEmpty) {
        return cached;
      }
      throw Exception('Koneksi internet gagal. Periksa jaringan Anda.');
    } catch (e) {
      // Fallback ke cache SQLite jika ada
      final cached = await DBHelper.instance.getCachedProducts();
      if (cached.isNotEmpty) {
        return cached;
      }
      throw Exception('Terjadi kesalahan saat memuat data: $e');
    }
  }

  // 2. GET https://dummyjson.com/products
  // Mengambil seluruh produk atau kosmetik gabungan
  static Future<List<ProductModel>> getAllProducts({int limit = 30}) async {
    final url = Uri.parse('$baseUrl?limit=$limit');
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> productsJson = data['products'] ?? [];
        final products = productsJson.map((json) => ProductModel.fromJson(json)).toList();

        try {
          await DBHelper.instance.saveProductsCache(products);
        } catch (_) {}

        return products;
      } else {
        throw Exception('Gagal memuat katalog produk. Kode status: ${response.statusCode}');
      }
    } on SocketException {
      final cached = await DBHelper.instance.getCachedProducts();
      if (cached.isNotEmpty) {
        return cached;
      }
      throw Exception('Koneksi internet gagal. Periksa koneksi Anda.');
    } catch (e) {
      final cached = await DBHelper.instance.getCachedProducts();
      if (cached.isNotEmpty) {
        return cached;
      }
      throw Exception('Terjadi kesalahan saat mengambil produk: $e');
    }
  }

  // 3. GET https://dummyjson.com/products/search?q=lipstick
  // Melakukan pencarian produk kosmetik berdasarkan kata kunci
  static Future<List<ProductModel>> searchProducts(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) {
      return getBeautyProducts();
    }

    final url = Uri.parse('$baseUrl/search?q=${Uri.encodeComponent(cleanQuery)}');
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> productsJson = data['products'] ?? [];
        return productsJson.map((json) => ProductModel.fromJson(json)).toList();
      } else {
        throw Exception('Pencarian gagal. Kode status: ${response.statusCode}');
      }
    } on SocketException {
      throw Exception('Koneksi internet gagal saat melakukan pencarian.');
    } catch (e) {
      throw Exception('Gagal melakukan pencarian: $e');
    }
  }

  // 4. GET https://dummyjson.com/products/1
  // Mengambil detail produk kosmetik berdasarkan ID (API atau produk lokal)
  static Future<ProductModel> getProductById(int id) async {
    // Jika ID >= 1000, periksa dulu di produk lokal SQLite
    if (id >= 1000) {
      final localProd = await DBHelper.instance.getCachedProductById(id);
      if (localProd != null) {
        return localProd;
      }
    }

    final url = Uri.parse('$baseUrl/$id');
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final product = ProductModel.fromJson(data);

        // Update di cache SQLite
        try {
          await DBHelper.instance.saveProductsCache([product]);
        } catch (_) {}

        return product;
      } else {
        throw Exception('Gagal memuat detail produk. Kode status: ${response.statusCode}');
      }
    } on SocketException {
      final cached = await DBHelper.instance.getCachedProductById(id);
      if (cached != null) {
        return cached;
      }
      throw Exception('Koneksi internet gagal. Detail produk tidak tersedia offline.');
    } catch (e) {
      final cached = await DBHelper.instance.getCachedProductById(id);
      if (cached != null) {
        return cached;
      }
      throw Exception('Terjadi kesalahan saat memuat detail produk: $e');
    }
  }

  // Mendukung kategori kosmetik lainnya seperti skin-care & fragrances
  static Future<List<ProductModel>> getProductsByCategory(String category) async {
    final url = Uri.parse('$baseUrl/category/$category');
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> productsJson = data['products'] ?? [];
        final products = productsJson.map((json) => ProductModel.fromJson(json)).toList();

        try {
          await DBHelper.instance.saveProductsCache(products);
        } catch (_) {}

        return products;
      } else {
        throw Exception('Gagal memuat produk $category. Kode status: ${response.statusCode}');
      }
    } on SocketException {
      final cached = await DBHelper.instance.getCachedProducts();
      final catLower = category.toLowerCase();
      final targetCat = catLower == 'fragrances'
          ? 'parfum'
          : (catLower == 'skin-care' ? 'body care' : catLower);
      final filtered = cached.where((p) => p.category.toLowerCase() == targetCat).toList();
      if (filtered.isNotEmpty) return filtered;
      throw Exception('Koneksi internet gagal. Periksa jaringan Anda.');
    } catch (e) {
      throw Exception('Gagal memuat kategori $category: $e');
    }
  }
}
