class OrderItemModel {
  final int? id;
  final int? orderId;
  final int productId;
  final String title;
  final double price;
  final String thumbnail;
  final int quantity;

  OrderItemModel({
    this.id,
    this.orderId,
    required this.productId,
    required this.title,
    required this.price,
    required this.thumbnail,
    required this.quantity,
  });

  double get totalPrice => price * quantity;

  Map<String, dynamic> toMap([int? explicitOrderId]) {
    return {
      if (id != null) 'id': id,
      'order_id': explicitOrderId ?? orderId,
      'product_id': productId,
      'title': title,
      'price': price,
      'thumbnail': thumbnail,
      'quantity': quantity,
    };
  }

  factory OrderItemModel.fromMap(Map<String, dynamic> map) {
    return OrderItemModel(
      id: map['id'] as int?,
      orderId: map['order_id'] as int?,
      productId: map['product_id'] as int? ?? 0,
      title: map['title'] as String? ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0.0,
      thumbnail: map['thumbnail'] as String? ?? '',
      quantity: map['quantity'] as int? ?? 1,
    );
  }
}

class OrderModel {
  final int? id;
  final int userId;
  final String orderNumber;
  final double totalAmount;
  final String paymentMethod;
  final String shippingAddress;
  String status;
  final String orderDate;
  List<OrderItemModel> items;

  OrderModel({
    this.id,
    required this.userId,
    required this.orderNumber,
    required this.totalAmount,
    required this.paymentMethod,
    required this.shippingAddress,
    this.status = 'Diproses',
    required this.orderDate,
    this.items = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'order_number': orderNumber,
      'total_amount': totalAmount,
      'payment_method': paymentMethod,
      'shipping_address': shippingAddress,
      'status': status,
      'order_date': orderDate,
    };
  }

  factory OrderModel.fromMap(Map<String, dynamic> map, [List<OrderItemModel>? items]) {
    return OrderModel(
      id: map['id'] as int?,
      userId: map['user_id'] as int? ?? 0,
      orderNumber: map['order_number'] as String? ?? '',
      totalAmount: (map['total_amount'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: map['payment_method'] as String? ?? 'Transfer Bank',
      shippingAddress: map['shipping_address'] as String? ?? '',
      status: map['status'] as String? ?? 'Diproses',
      orderDate: map['order_date'] as String? ?? '',
      items: items ?? [],
    );
  }
}
