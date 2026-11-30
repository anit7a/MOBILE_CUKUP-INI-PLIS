import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show sqfliteFfiInit, databaseFactoryFfi;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart' show databaseFactoryFfiWeb;
import 'package:path/path.dart';
import '../models/user_model.dart';
import '../models/cart_item_model.dart';
import '../models/favorite_model.dart';
import '../models/order_model.dart';
import '../models/product_model.dart';

class DBHelper {
  static final DBHelper instance = DBHelper._init();
  static Database? _database;
  static bool _platformInitialized = false;

  DBHelper._init();

  // Inisialisasi platform database sesuai target (Android native, Web, Desktop)
  static void initPlatformDatabase() {
    if (_platformInitialized) return;
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    // Untuk Android dan iOS: gunakan sqflite native bawaan platform tanpa mengubah databaseFactory
    _platformInitialized = true;
  }

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    initPlatformDatabase();
    _database = await _initDB('glow_beauty.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    String path;
    if (kIsWeb) {
      path = filePath;
    } else {
      final dbPath = await getDatabasesPath();
      path = join(dbPath, filePath);
    }

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    // 1. Users table
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        phone TEXT,
        address TEXT,
        created_at TEXT
      )
    ''');

    // 2. Cart table
    await db.execute('''
      CREATE TABLE cart (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        price REAL NOT NULL,
        thumbnail TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        category TEXT
      )
    ''');

    // 3. Favorites table
    await db.execute('''
      CREATE TABLE favorites (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        price REAL NOT NULL,
        thumbnail TEXT NOT NULL,
        category TEXT,
        rating REAL
      )
    ''');

    // 4. Orders table
    await db.execute('''
      CREATE TABLE orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        order_number TEXT NOT NULL,
        total_amount REAL NOT NULL,
        payment_method TEXT NOT NULL,
        shipping_address TEXT NOT NULL,
        status TEXT NOT NULL,
        order_date TEXT NOT NULL
      )
    ''');

    // 5. Order Items table
    await db.execute('''
      CREATE TABLE order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        price REAL NOT NULL,
        thumbnail TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
      )
    ''');

    // 6. Cached Products table
    await db.execute('''
      CREATE TABLE cached_products (
        id INTEGER PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT,
        category TEXT,
        price REAL NOT NULL,
        discount_percentage REAL,
        rating REAL,
        stock INTEGER,
        brand TEXT,
        thumbnail TEXT,
        images_json TEXT
      )
    ''');
  }

  // ================= USER OPERATIONS =================
  Future<int> registerUser(UserModel user) async {
    final db = await database;
    final existing = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [user.email.trim().toLowerCase()],
    );
    if (existing.isNotEmpty) {
      throw Exception('Email sudah terdaftar. Silakan gunakan email lain atau login.');
    }
    return await db.insert('users', {
      'name': user.name,
      'email': user.email.trim().toLowerCase(),
      'password': user.password,
      'phone': user.phone,
      'address': user.address,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<UserModel?> loginUser(String email, String password) async {
    final db = await database;
    final res = await db.query(
      'users',
      where: 'email = ? AND password = ?',
      whereArgs: [email.trim().toLowerCase(), password],
    );
    if (res.isNotEmpty) {
      return UserModel.fromMap(res.first);
    }
    return null;
  }

  Future<UserModel?> getUserById(int id) async {
    final db = await database;
    final res = await db.query('users', where: 'id = ?', whereArgs: [id]);
    if (res.isNotEmpty) {
      return UserModel.fromMap(res.first);
    }
    return null;
  }

  Future<int> updateUserProfile(UserModel user) async {
    final db = await database;
    return await db.update(
      'users',
      {
        'name': user.name,
        'phone': user.phone,
        'address': user.address,
      },
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  // ================= CART OPERATIONS =================
  Future<void> addToCart(CartItemModel item) async {
    final db = await database;
    final existing = await db.query(
      'cart',
      where: 'user_id = ? AND product_id = ?',
      whereArgs: [item.userId, item.productId],
    );

    if (existing.isNotEmpty) {
      final currentQty = existing.first['quantity'] as int? ?? 1;
      final newQty = currentQty + item.quantity;
      await db.update(
        'cart',
        {'quantity': newQty},
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
    } else {
      await db.insert('cart', item.toMap());
    }
  }

  Future<List<CartItemModel>> getCartItems(int userId) async {
    final db = await database;
    final res = await db.query('cart', where: 'user_id = ?', whereArgs: [userId]);
    return res.map((e) => CartItemModel.fromMap(e)).toList();
  }

  Future<void> updateCartQuantity(int cartId, int quantity) async {
    final db = await database;
    if (quantity <= 0) {
      await removeFromCart(cartId);
    } else {
      await db.update(
        'cart',
        {'quantity': quantity},
        where: 'id = ?',
        whereArgs: [cartId],
      );
    }
  }

  Future<void> removeFromCart(int cartId) async {
    final db = await database;
    await db.delete('cart', where: 'id = ?', whereArgs: [cartId]);
  }

  Future<void> clearCart(int userId) async {
    final db = await database;
    await db.delete('cart', where: 'user_id = ?', whereArgs: [userId]);
  }

  Future<int> getCartCount(int userId) async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT SUM(quantity) as total FROM cart WHERE user_id = ?',
      [userId],
    );
    final count = res.first['total'];
    if (count == null) return 0;
    return (count as num).toInt();
  }

  // ================= FAVORITES OPERATIONS =================
  Future<bool> toggleFavorite(FavoriteModel favorite) async {
    final db = await database;
    final existing = await db.query(
      'favorites',
      where: 'user_id = ? AND product_id = ?',
      whereArgs: [favorite.userId, favorite.productId],
    );

    if (existing.isNotEmpty) {
      await db.delete(
        'favorites',
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
      return false; // Removed
    } else {
      await db.insert('favorites', favorite.toMap());
      return true; // Added
    }
  }

  Future<bool> isFavorite(int userId, int productId) async {
    final db = await database;
    final res = await db.query(
      'favorites',
      where: 'user_id = ? AND product_id = ?',
      whereArgs: [userId, productId],
    );
    return res.isNotEmpty;
  }

  Future<List<FavoriteModel>> getFavorites(int userId) async {
    final db = await database;
    final res = await db.query('favorites', where: 'user_id = ?', whereArgs: [userId]);
    return res.map((e) => FavoriteModel.fromMap(e)).toList();
  }

  Future<void> removeFavorite(int userId, int productId) async {
    final db = await database;
    await db.delete(
      'favorites',
      where: 'user_id = ? AND product_id = ?',
      whereArgs: [userId, productId],
    );
  }

  // ================= ORDER OPERATIONS =================
  Future<int> createOrder({
    required OrderModel order,
    required List<OrderItemModel> items,
  }) async {
    final db = await database;
    return await db.transaction<int>((txn) async {
      final orderId = await txn.insert('orders', order.toMap());
      for (final item in items) {
        await txn.insert('order_items', item.toMap(orderId));
      }
      // Hapus keranjang setelah checkout berhasil
      await txn.delete('cart', where: 'user_id = ?', whereArgs: [order.userId]);
      return orderId;
    });
  }

  Future<List<OrderModel>> getOrders(int userId) async {
    final db = await database;
    final orderRows = await db.query(
      'orders',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'id DESC',
    );

    List<OrderModel> orders = [];
    for (final oMap in orderRows) {
      final orderId = oMap['id'] as int;
      final itemRows = await db.query(
        'order_items',
        where: 'order_id = ?',
        whereArgs: [orderId],
      );
      final items = itemRows.map((e) => OrderItemModel.fromMap(e)).toList();
      orders.add(OrderModel.fromMap(oMap, items));
    }
    return orders;
  }

  Future<OrderModel?> getOrderById(int orderId) async {
    final db = await database;
    final orderRows = await db.query('orders', where: 'id = ?', whereArgs: [orderId]);
    if (orderRows.isEmpty) return null;

    final itemRows = await db.query('order_items', where: 'order_id = ?', whereArgs: [orderId]);
    final items = itemRows.map((e) => OrderItemModel.fromMap(e)).toList();
    return OrderModel.fromMap(orderRows.first, items);
  }

  Future<int> updateOrderStatus(int orderId, String newStatus) async {
    final db = await database;
    return await db.update(
      'orders',
      {'status': newStatus},
      where: 'id = ?',
      whereArgs: [orderId],
    );
  }

  // ================= PRODUCT CACHE OPERATIONS =================
  Future<void> saveProductsCache(List<ProductModel> products) async {
    final db = await database;
    final batch = db.batch();
    for (final p in products) {
      batch.insert(
        'cached_products',
        p.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<ProductModel>> getCachedProducts() async {
    final db = await database;
    final res = await db.query('cached_products');
    return res.map((e) => ProductModel.fromDbMap(e)).toList();
  }

  Future<ProductModel?> getCachedProductById(int id) async {
    final db = await database;
    final res = await db.query('cached_products', where: 'id = ?', whereArgs: [id]);
    if (res.isNotEmpty) {
      return ProductModel.fromDbMap(res.first);
    }
    return null;
  }
}
