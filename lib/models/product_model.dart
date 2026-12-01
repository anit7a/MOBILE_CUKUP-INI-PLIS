import 'dart:convert';

class ReviewModel {
  final double rating;
  final String comment;
  final String date;
  final String reviewerName;
  final String reviewerEmail;

  ReviewModel({
    required this.rating,
    required this.comment,
    required this.date,
    required this.reviewerName,
    required this.reviewerEmail,
  });

  factory ReviewModel.fromJson(Map<String, dynamic> json) {
    return ReviewModel(
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      comment: json['comment'] as String? ?? '',
      date: json['date'] as String? ?? '',
      reviewerName: json['reviewerName'] as String? ?? 'Pengguna',
      reviewerEmail: json['reviewerEmail'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rating': rating,
      'comment': comment,
      'date': date,
      'reviewerName': reviewerName,
      'reviewerEmail': reviewerEmail,
    };
  }
}

class ProductModel {
  final int id;
  final String title;
  final String description;
  final String category;
  final double price;
  final double discountPercentage;
  final double rating;
  final int stock;
  final List<String> tags;
  final String brand;
  final String sku;
  final double weight;
  final String warrantyInformation;
  final String shippingInformation;
  final String availabilityStatus;
  final List<ReviewModel> reviews;
  final String returnPolicy;
  final int minimumOrderQuantity;
  final List<String> images;
  final String thumbnail;

  ProductModel({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.price,
    this.discountPercentage = 0.0,
    this.rating = 0.0,
    this.stock = 0,
    this.tags = const [],
    this.brand = 'Glow Beauty',
    this.sku = '',
    this.weight = 0.0,
    this.warrantyInformation = '',
    this.shippingInformation = '',
    this.availabilityStatus = 'In Stock',
    this.reviews = const [],
    this.returnPolicy = '',
    this.minimumOrderQuantity = 1,
    this.images = const [],
    required this.thumbnail,
  });

  /// Normalisasi harga & kategori kanonik untuk produk API maupun cache
  static double normalizePrice(int id, double rawPrice) {
    const Map<int, double> canonicalApiPrices = {
      1: 155000,   // Essence Mascara Lash Princess
      2: 310000,   // Eyeshadow Palette with Mirror
      3: 232000,   // Powder Canister
      4: 199000,   // Red Lipstick
      5: 139000,   // Red Nail Polish
      6: 775000,   // Calvin Klein CK One
      7: 1950000,  // Chanel Coco Noir Eau De
      8: 1250000,  // Dior J'adore
      9: 1085000,  // Dolce Shine Eau de
      10: 1240000, // Gucci Bloom Eau de
      118: 139000, // Attitude Super Leaves Hand Soap
      119: 199000, // Olay Ultra Moisture Shea Butter Body Wash
      120: 155000, // Vaseline Men Body and Face Lotion
    };
    if (canonicalApiPrices.containsKey(id)) {
      return canonicalApiPrices[id]!;
    }
    if (rawPrice <= 0) return 49000;
    // Jika masih satuan USD (< 1000), konversi ke Rupiah bulat kelipatan Rp1.000
    if (rawPrice < 1000) {
      final converted = ((rawPrice * 15500) / 1000).round() * 1000;
      return converted < 15000 ? 15000 : converted.toDouble();
    }
    return rawPrice.roundToDouble();
  }

  static String normalizeCategory(int id, String rawCategory, String title) {
    const Map<int, String> canonicalApiCategories = {
      1: 'Mascara',
      2: 'Makeup',
      3: 'Bedak',
      4: 'Lipstick',
      5: 'Makeup',
      6: 'Parfum',
      7: 'Parfum',
      8: 'Parfum',
      9: 'Parfum',
      10: 'Parfum',
      118: 'Body Care',
      119: 'Body Care',
      120: 'Body Care',
    };
    if (canonicalApiCategories.containsKey(id)) {
      return canonicalApiCategories[id]!;
    }
    final catLower = rawCategory.trim().toLowerCase();
    final titleLower = title.toLowerCase();
    if (catLower == 'fragrances' || catLower == 'perfumes') return 'Parfum';
    if (catLower == 'skin-care') return 'Body Care';
    if (catLower == 'foundation & cushion') {
      return titleLower.contains('cushion') ? 'Cushion' : 'Foundation';
    }
    if (catLower == 'mascara & eyeliner') {
      return titleLower.contains('eyeliner') ? 'Eyeliner' : 'Mascara';
    }
    if (catLower == 'beauty') {
      if (titleLower.contains('mascara')) return 'Mascara';
      if (titleLower.contains('eyeliner')) return 'Eyeliner';
      if (titleLower.contains('lipstick')) return 'Lipstick';
      if (titleLower.contains('powder')) return 'Bedak';
      return 'Makeup';
    }
    return rawCategory.isNotEmpty ? rawCategory : 'Skincare';
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    var rawReviews = json['reviews'];
    List<ReviewModel> reviewList = [];
    if (rawReviews is List) {
      reviewList = rawReviews
          .map((r) => ReviewModel.fromJson(r as Map<String, dynamic>))
          .toList();
    }

    var rawImages = json['images'];
    List<String> imageList = [];
    if (rawImages is List) {
      imageList = rawImages.map((img) => img.toString()).toList();
    }

    var rawTags = json['tags'];
    List<String> tagList = [];
    if (rawTags is List) {
      tagList = rawTags.map((t) => t.toString()).toList();
    }

    final int prodId = json['id'] as int? ?? 0;
    final String prodTitle = json['title'] as String? ?? 'Produk Kosmetik';
    final String rawCategory = json['category'] as String? ?? 'Makeup';
    final double rawPrice = (json['price'] as num?)?.toDouble() ?? 0.0;

    return ProductModel(
      id: prodId,
      title: prodTitle,
      description: json['description'] as String? ?? 'Deskripsi produk',
      category: normalizeCategory(prodId, rawCategory, prodTitle),
      price: normalizePrice(prodId, rawPrice),
      discountPercentage: (json['discountPercentage'] as num?)?.toDouble() ?? 0.0,
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      tags: tagList,
      brand: json['brand'] as String? ?? 'Glow Beauty',
      sku: json['sku'] as String? ?? '',
      weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
      warrantyInformation: json['warrantyInformation'] as String? ?? '',
      shippingInformation: json['shippingInformation'] as String? ?? '',
      availabilityStatus: json['availabilityStatus'] as String? ?? 'In Stock',
      reviews: reviewList,
      returnPolicy: json['returnPolicy'] as String? ?? '',
      minimumOrderQuantity: (json['minimumOrderQuantity'] as num?)?.toInt() ?? 1,
      images: imageList.isNotEmpty ? imageList : (json['thumbnail'] != null ? [json['thumbnail'].toString()] : []),
      thumbnail: json['thumbnail'] as String? ?? '',
    );
  }

  Map<String, dynamic> toDbMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category,
      'price': price,
      'discount_percentage': discountPercentage,
      'rating': rating,
      'stock': stock,
      'brand': brand,
      'thumbnail': thumbnail,
      'images_json': jsonEncode(images),
    };
  }

  factory ProductModel.fromDbMap(Map<String, dynamic> map) {
    List<String> images = [];
    if (map['images_json'] != null) {
      try {
        final decoded = jsonDecode(map['images_json'] as String);
        if (decoded is List) {
          images = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }

    final int prodId = map['id'] as int? ?? 0;
    final String prodTitle = map['title'] as String? ?? '';
    final String rawCategory = map['category'] as String? ?? 'Makeup';
    final double rawPrice = (map['price'] as num?)?.toDouble() ?? 0.0;

    return ProductModel(
      id: prodId,
      title: prodTitle,
      description: map['description'] as String? ?? '',
      category: normalizeCategory(prodId, rawCategory, prodTitle),
      price: normalizePrice(prodId, rawPrice),
      discountPercentage: (map['discount_percentage'] as num?)?.toDouble() ?? 0.0,
      rating: (map['rating'] as num?)?.toDouble() ?? 0.0,
      stock: (map['stock'] as num?)?.toInt() ?? 0,
      brand: map['brand'] as String? ?? 'Glow Beauty',
      thumbnail: map['thumbnail'] as String? ?? '',
      images: images.isNotEmpty ? images : (map['thumbnail'] != null ? [map['thumbnail'].toString()] : []),
    );
  }
}
