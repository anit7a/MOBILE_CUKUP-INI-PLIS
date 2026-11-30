class FavoriteModel {
  final int? id;
  final int userId;
  final int productId;
  final String title;
  final double price;
  final String thumbnail;
  final String category;
  final double rating;

  FavoriteModel({
    this.id,
    required this.userId,
    required this.productId,
    required this.title,
    required this.price,
    required this.thumbnail,
    this.category = 'beauty',
    this.rating = 0.0,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'product_id': productId,
      'title': title,
      'price': price,
      'thumbnail': thumbnail,
      'category': category,
      'rating': rating,
    };
  }

  factory FavoriteModel.fromMap(Map<String, dynamic> map) {
    return FavoriteModel(
      id: map['id'] as int?,
      userId: map['user_id'] as int? ?? 0,
      productId: map['product_id'] as int? ?? 0,
      title: map['title'] as String? ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0.0,
      thumbnail: map['thumbnail'] as String? ?? '',
      category: map['category'] as String? ?? 'beauty',
      rating: (map['rating'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
