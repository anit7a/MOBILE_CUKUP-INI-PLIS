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
  final String? transactionId;
  final double totalAmount;
  final String paymentMethod;
  String paymentStatus; // 'pending', 'paid', 'failed', 'expired', 'cancelled'
  String orderStatus;   // 'diproses', 'dikirim', 'selesai'
  final String shippingAddress;
  final String orderDate;
  final String? createdAt;
  final String? updatedAt;
  final String? qrCodeUrl;
  final String? qrString;
  final String? expiryTime;
  List<OrderItemModel> items;

  OrderModel({
    this.id,
    required this.userId,
    required this.orderNumber,
    this.transactionId,
    required this.totalAmount,
    required this.paymentMethod,
    this.paymentStatus = 'paid',
    this.orderStatus = 'diproses',
    String? status,
    required this.shippingAddress,
    required this.orderDate,
    this.createdAt,
    this.updatedAt,
    this.qrCodeUrl,
    this.qrString,
    this.expiryTime,
    this.items = const [],
  }) {
    // Sinkronisasi field status lama bila disediakan
    if (status != null && status.isNotEmpty) {
      orderStatus = status.toLowerCase();
    }
  }

  // Getter dan setter untuk status pengiriman (kompatibilitas kode lama)
  String get status {
    if (orderStatus.isEmpty) return 'Diproses';
    // Format capitalize: 'diproses' -> 'Diproses'
    return orderStatus[0].toUpperCase() + orderStatus.substring(1).toLowerCase();
  }

  set status(String val) {
    orderStatus = val.toLowerCase();
  }

  bool get isPaid => paymentStatus.toLowerCase() == 'paid';
  bool get isPendingPayment => paymentStatus.toLowerCase() == 'pending';
  bool get isExpired => paymentStatus.toLowerCase() == 'expired';
  bool get isCancelled => paymentStatus.toLowerCase() == 'cancelled';
  bool get isFailed => paymentStatus.toLowerCase() == 'failed';

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'order_number': orderNumber,
      'transaction_id': transactionId,
      'total_amount': totalAmount,
      'payment_method': paymentMethod,
      'payment_status': paymentStatus,
      'order_status': orderStatus,
      'status': status,
      'shipping_address': shippingAddress,
      'order_date': orderDate,
      'created_at': createdAt ?? DateTime.now().toIso8601String(),
      'updated_at': updatedAt ?? DateTime.now().toIso8601String(),
      'qr_code_url': qrCodeUrl,
      'qr_string': qrString,
      'expiry_time': expiryTime,
    };
  }

  factory OrderModel.fromMap(Map<String, dynamic> map, [List<OrderItemModel>? items]) {
    final rawOrderStatus = map['order_status'] as String? ?? map['status'] as String? ?? 'diproses';
    final rawPaymentStatus = map['payment_status'] as String? ?? 'paid';

    return OrderModel(
      id: map['id'] as int?,
      userId: map['user_id'] as int? ?? 0,
      orderNumber: map['order_number'] as String? ?? '',
      transactionId: map['transaction_id'] as String?,
      totalAmount: (map['total_amount'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: map['payment_method'] as String? ?? 'Transfer Bank',
      paymentStatus: rawPaymentStatus,
      orderStatus: rawOrderStatus.toLowerCase(),
      shippingAddress: map['shipping_address'] as String? ?? '',
      orderDate: map['order_date'] as String? ?? '',
      createdAt: map['created_at'] as String?,
      updatedAt: map['updated_at'] as String?,
      qrCodeUrl: map['qr_code_url'] as String?,
      qrString: map['qr_string'] as String?,
      expiryTime: map['expiry_time'] as String?,
      items: items ?? [],
    );
  }

  OrderModel copyWith({
    int? id,
    int? userId,
    String? orderNumber,
    String? transactionId,
    double? totalAmount,
    String? paymentMethod,
    String? paymentStatus,
    String? orderStatus,
    String? shippingAddress,
    String? orderDate,
    String? createdAt,
    String? updatedAt,
    String? qrCodeUrl,
    String? qrString,
    String? expiryTime,
    List<OrderItemModel>? items,
  }) {
    return OrderModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      orderNumber: orderNumber ?? this.orderNumber,
      transactionId: transactionId ?? this.transactionId,
      totalAmount: totalAmount ?? this.totalAmount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      orderStatus: orderStatus ?? this.orderStatus,
      shippingAddress: shippingAddress ?? this.shippingAddress,
      orderDate: orderDate ?? this.orderDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      qrCodeUrl: qrCodeUrl ?? this.qrCodeUrl,
      qrString: qrString ?? this.qrString,
      expiryTime: expiryTime ?? this.expiryTime,
      items: items ?? this.items,
    );
  }
}
