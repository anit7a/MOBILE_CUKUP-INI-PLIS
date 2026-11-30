import 'package:flutter_test/flutter_test.dart';
import 'package:toko_kosmetik/models/product_model.dart';
import 'package:toko_kosmetik/models/cart_item_model.dart';
import 'package:toko_kosmetik/models/user_model.dart';

void main() {
  group('ProductModel Parsing Test', () {
    test('ProductModel parses JSON correctly', () {
      final sampleJson = {
        'id': 1,
        'title': 'Essence Mascara Lash Princess',
        'description': 'Volumizing mascara',
        'category': 'beauty',
        'price': 9.99,
        'discountPercentage': 10.5,
        'rating': 4.5,
        'stock': 99,
        'brand': 'Essence',
        'thumbnail': 'https://example.com/mascara.jpg',
        'images': ['https://example.com/1.jpg', 'https://example.com/2.jpg'],
        'reviews': [
          {
            'rating': 5,
            'comment': 'Sangat bagus!',
            'date': '2026-11-30',
            'reviewerName': 'Nita',
            'reviewerEmail': 'nita@example.com'
          }
        ]
      };

      final product = ProductModel.fromJson(sampleJson);

      expect(product.id, 1);
      expect(product.title, 'Essence Mascara Lash Princess');
      expect(product.price, 9.99);
      expect(product.category, 'beauty');
      expect(product.reviews.length, 1);
      expect(product.reviews.first.reviewerName, 'Nita');
    });

    test('CartItemModel calculates total price correctly', () {
      final item = CartItemModel(
        userId: 1,
        productId: 10,
        title: 'Lipstik Matte',
        price: 15.0,
        thumbnail: 'https://example.com/thumb.jpg',
        quantity: 3,
      );

      expect(item.totalPrice, 45.0);
    });

    test('UserModel converts to and from Map correctly', () {
      final user = UserModel(
        name: 'Nita Kosmetik',
        email: 'nita@beauty.com',
        password: 'password123',
        phone: '08123456789',
        address: 'Jl. Melati No. 10',
      );

      final map = user.toMap();
      final fromMapUser = UserModel.fromMap(map);

      expect(fromMapUser.name, 'Nita Kosmetik');
      expect(fromMapUser.email, 'nita@beauty.com');
      expect(fromMapUser.phone, '08123456789');
    });
  });
}
