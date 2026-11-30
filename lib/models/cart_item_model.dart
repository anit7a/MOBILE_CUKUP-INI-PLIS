class CartItemModel {
  final int? id;
  final int userId;
  final int productId;
  final String title;
  final double price;
  final String thumbnail;
  int quantity;
  final String category;

  CartItemModel({
    this.id,
    required this.userId,
    required this.productId,
    required this.title,
    required this.price,
    required this.thumbnail,
    required this.quantity,
    this.category = 'beauty',
  });

  double get totalPrice => price * quantity;

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'product_id': productId,
      'title': title,
      'price': price,
      'thumbnail': thumbnail,
      'quantity': quantity,
      'category': category,
    };
  }

  factory CartItemModel.fromMap(Map<String, dynamic> map) {
    return CartItemModel(
      id: map['id'] as int?,
      userId: map['user_id'] as int? ?? 0,
      productId: map['product_id'] as int? ?? 0,
      title: map['title'] as String? ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0.0,
      thumbnail: map['thumbnail'] as String? ?? '',
      quantity: map['quantity'] as int? ?? 1,
      category: map['category'] as String? ?? 'beauty',
    );
  }
}
