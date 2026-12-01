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
import '../data/local_products_data.dart';

class DBHelper {
  static final DBHelper instance = DBHelper._init();
  static Database? _database;
  static bool _platformInitialized = false;
  static bool _catalogSyncedThisSession = false;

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
      version: 4,
      onCreate: _createDB,
      onUpgrade: _onUpgradeDB,
    );
  }

  Future<void> _onUpgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Pastikan tabel order_details ada sebagai alias/view atau tabel terpisah
      await db.execute('''
        CREATE TABLE IF NOT EXISTS order_details (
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
    }

    if (oldVersion < 3) {
      // Migrasi tabel orders untuk mendukung Midtrans QRIS (payment_status & order_status)
      try {
        final columns = await db.rawQuery('PRAGMA table_info(orders)');
        final columnNames = columns.map((c) => c['name'] as String).toSet();

        if (!columnNames.contains('transaction_id')) {
          await db.execute('ALTER TABLE orders ADD COLUMN transaction_id TEXT');
        }
        if (!columnNames.contains('payment_status')) {
          await db.execute("ALTER TABLE orders ADD COLUMN payment_status TEXT DEFAULT 'paid'");
        }
        if (!columnNames.contains('order_status')) {
          await db.execute("ALTER TABLE orders ADD COLUMN order_status TEXT DEFAULT 'diproses'");
        }
        if (!columnNames.contains('created_at')) {
          await db.execute('ALTER TABLE orders ADD COLUMN created_at TEXT');
        }
        if (!columnNames.contains('updated_at')) {
          await db.execute('ALTER TABLE orders ADD COLUMN updated_at TEXT');
        }
        if (!columnNames.contains('qr_code_url')) {
          await db.execute('ALTER TABLE orders ADD COLUMN qr_code_url TEXT');
        }
        if (!columnNames.contains('qr_string')) {
          await db.execute('ALTER TABLE orders ADD COLUMN qr_string TEXT');
        }
        if (!columnNames.contains('expiry_time')) {
          await db.execute('ALTER TABLE orders ADD COLUMN expiry_time TEXT');
        }
      } catch (e) {
        // Abaikan jika kolom sudah ada
      }
    }

    if (oldVersion < 4) {
      // Sinkronisasi seluruh 73 produk (harga Rupiah bulat, gambar relevan, kategori akurat)
      // serta menyelaraskan tabel favorites dan cart agar konsisten dengan katalog utama.
      await _syncCatalogData(db);
    }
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
        transaction_id TEXT,
        total_amount REAL NOT NULL,
        payment_method TEXT NOT NULL,
        payment_status TEXT NOT NULL DEFAULT 'paid',
        order_status TEXT NOT NULL DEFAULT 'diproses',
        status TEXT NOT NULL,
        shipping_address TEXT NOT NULL,
        order_date TEXT NOT NULL,
        created_at TEXT,
        updated_at TEXT,
        qr_code_url TEXT,
        qr_string TEXT,
        expiry_time TEXT
      )
    ''');

    // 5. Order Items / Details table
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

    await db.execute('''
      CREATE TABLE IF NOT EXISTS order_details (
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
    bool clearUserCart = true,
  }) async {
    final db = await database;
    return await db.transaction<int>((txn) async {
      final orderId = await txn.insert('orders', order.toMap());
      for (final item in items) {
        final itemMap = item.toMap(orderId);
        await txn.insert('order_items', itemMap);
        await txn.insert('order_details', itemMap);
      }
      // Hapus keranjang jika checkout berasal dari keranjang belanja
      if (clearUserCart) {
        await txn.delete('cart', where: 'user_id = ?', whereArgs: [order.userId]);
      }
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

  Future<OrderModel?> getOrderByOrderNumber(String orderNumber) async {
    final db = await database;
    final orderRows = await db.query('orders', where: 'order_number = ?', whereArgs: [orderNumber]);
    if (orderRows.isEmpty) return null;

    final orderId = orderRows.first['id'] as int;
    final itemRows = await db.query('order_items', where: 'order_id = ?', whereArgs: [orderId]);
    final items = itemRows.map((e) => OrderItemModel.fromMap(e)).toList();
    return OrderModel.fromMap(orderRows.first, items);
  }

  Future<int> updateOrderStatus(int orderId, String newStatus) async {
    final db = await database;
    final normalized = newStatus.toLowerCase();
    final capitalized = normalized[0].toUpperCase() + normalized.substring(1);
    return await db.update(
      'orders',
      {
        'order_status': normalized,
        'status': capitalized,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [orderId],
    );
  }

  Future<int> updatePaymentStatus({
    required int orderId,
    required String paymentStatus,
    String? orderStatus,
    String? transactionId,
  }) async {
    final db = await database;
    final Map<String, dynamic> updateFields = {
      'payment_status': paymentStatus.toLowerCase(),
      'updated_at': DateTime.now().toIso8601String(),
    };

    if (orderStatus != null) {
      final normalized = orderStatus.toLowerCase();
      updateFields['order_status'] = normalized;
      updateFields['status'] = normalized[0].toUpperCase() + normalized.substring(1);
    }
    if (transactionId != null) {
      updateFields['transaction_id'] = transactionId;
    }

    return await db.update(
      'orders',
      updateFields,
      where: 'id = ?',
      whereArgs: [orderId],
    );
  }

  Future<int> updatePaymentStatusByOrderNumber({
    required String orderNumber,
    required String paymentStatus,
    String? orderStatus,
    String? transactionId,
  }) async {
    final db = await database;
    final Map<String, dynamic> updateFields = {
      'payment_status': paymentStatus.toLowerCase(),
      'updated_at': DateTime.now().toIso8601String(),
    };

    if (orderStatus != null) {
      final normalized = orderStatus.toLowerCase();
      updateFields['order_status'] = normalized;
      updateFields['status'] = normalized[0].toUpperCase() + normalized.substring(1);
    }
    if (transactionId != null) {
      updateFields['transaction_id'] = transactionId;
    }

    return await db.update(
      'orders',
      updateFields,
      where: 'order_number = ?',
      whereArgs: [orderNumber],
    );
  }

  // ================= PRODUCT CACHE OPERATIONS =================
  Future<void> saveProductsCache(List<ProductModel> products) async {
    final db = await database;
    final batch = db.batch();
    for (final p in products) {
      final normalized = ProductModel(
        id: p.id,
        title: p.title,
        description: p.description,
        category: ProductModel.normalizeCategory(p.id, p.category, p.title),
        price: ProductModel.normalizePrice(p.id, p.price),
        discountPercentage: p.discountPercentage,
        rating: p.rating,
        stock: p.stock,
        tags: p.tags,
        brand: p.brand,
        sku: p.sku,
        weight: p.weight,
        warrantyInformation: p.warrantyInformation,
        shippingInformation: p.shippingInformation,
        availabilityStatus: p.availabilityStatus,
        reviews: p.reviews,
        returnPolicy: p.returnPolicy,
        minimumOrderQuantity: p.minimumOrderQuantity,
        images: p.images,
        thumbnail: p.thumbnail,
      );
      batch.insert(
        'cached_products',
        normalized.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    await _syncCartAndFavoritesFromCache(db);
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

  // ================= DATABASE SEEDING & SINGLE SOURCE OF TRUTH =================
  Future<void> _syncCatalogData(Database db) async {
    final allCanonical = [
      ...LocalProductsData.getInitialProducts(),
      ...LocalProductsData.getInitialApiProducts(),
    ];
    final batch = db.batch();
    for (final p in allCanonical) {
      batch.insert(
        'cached_products',
        p.toDbMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    await _syncCartAndFavoritesFromCache(db);
    _catalogSyncedThisSession = true;
  }

  /// Memastikan item di tabel favorites dan cart selalu memakai harga, judul, kategori,
  /// dan gambar terbaru dari tabel cached_products berdasarkan product_id.
  Future<void> _syncCartAndFavoritesFromCache(Database db) async {
    try {
      await db.rawUpdate('''
        UPDATE cart
        SET
          title = COALESCE((SELECT title FROM cached_products WHERE cached_products.id = cart.product_id), title),
          price = COALESCE((SELECT price FROM cached_products WHERE cached_products.id = cart.product_id), price),
          thumbnail = COALESCE((SELECT thumbnail FROM cached_products WHERE cached_products.id = cart.product_id), thumbnail),
          category = COALESCE((SELECT category FROM cached_products WHERE cached_products.id = cart.product_id), category)
      ''');

      await db.rawUpdate('''
        UPDATE favorites
        SET
          title = COALESCE((SELECT title FROM cached_products WHERE cached_products.id = favorites.product_id), title),
          price = COALESCE((SELECT price FROM cached_products WHERE cached_products.id = favorites.product_id), price),
          thumbnail = COALESCE((SELECT thumbnail FROM cached_products WHERE cached_products.id = favorites.product_id), thumbnail),
          category = COALESCE((SELECT category FROM cached_products WHERE cached_products.id = favorites.product_id), category)
      ''');
    } catch (_) {}
  }

  Future<void> seedInitialProductsIfEmpty() async {
    final db = await database;
    if (!_catalogSyncedThisSession) {
      await _syncCatalogData(db);
      return;
    }
    final countRes = await db.rawQuery('SELECT COUNT(*) as count FROM cached_products');
    final count = Sqflite.firstIntValue(countRes) ?? 0;
    if (count < 73) {
      await _syncCatalogData(db);
    }
  }

  Future<List<ProductModel>> getAllProductsFromLocalAndCache() async {
    await seedInitialProductsIfEmpty();
    final db = await database;
    final res = await db.query('cached_products', orderBy: 'id ASC');
    return res.map((e) => ProductModel.fromDbMap(e)).toList();
  }
}
