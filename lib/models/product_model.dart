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

    return ProductModel(
      id: json['id'] as int? ?? 0,
      title: json['title'] as String? ?? 'Produk Kosmetik',
      description: json['description'] as String? ?? 'Deskripsi produk',
      category: json['category'] as String? ?? 'beauty',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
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

    return ProductModel(
      id: map['id'] as int? ?? 0,
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      category: map['category'] as String? ?? 'beauty',
      price: (map['price'] as num?)?.toDouble() ?? 0.0,
      discountPercentage: (map['discount_percentage'] as num?)?.toDouble() ?? 0.0,
      rating: (map['rating'] as num?)?.toDouble() ?? 0.0,
      stock: (map['stock'] as num?)?.toInt() ?? 0,
      brand: map['brand'] as String? ?? 'Glow Beauty',
      thumbnail: map['thumbnail'] as String? ?? '',
      images: images.isNotEmpty ? images : (map['thumbnail'] != null ? [map['thumbnail'].toString()] : []),
    );
  }
}
