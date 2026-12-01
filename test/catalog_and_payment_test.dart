import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toko_kosmetik/data/local_products_data.dart';
import 'package:toko_kosmetik/models/product_model.dart';
import 'package:toko_kosmetik/screens/login_screen.dart';
import 'package:toko_kosmetik/screens/splash_screen.dart';
import 'package:toko_kosmetik/utils/currency_helper.dart';

void main() {
  test('All 73 catalog products have valid Rupiah integer prices, unique images, and valid categories', () {
    final local = LocalProductsData.getInitialProducts();
    final api = LocalProductsData.getInitialApiProducts();
    final all = [...local, ...api];

    expect(local.length, 60);
    expect(api.length, 13);
    expect(all.length, 73);

    final ids = all.map((p) => p.id).toSet();
    final thumbnails = all.map((p) => p.thumbnail).toSet();
    expect(ids.length, 73);
    expect(thumbnails.length, 73);

    for (final p in all) {
      expect(p.price >= 35000, isTrue, reason: '${p.title} price too low: ${p.price}');
      expect(p.price % 1, 0, reason: '${p.title} price should be integer Rupiah');
      expect(p.thumbnail.startsWith('https://'), isTrue);
      expect(p.category.isNotEmpty, isTrue);
    }

    // Spot check previously buggy products
    final dior = all.firstWhere((p) => p.id == 8);
    expect(dior.title, "Dior J'adore");
    expect(dior.price, 1250000);
    expect(dior.category, 'Parfum');

    final attitude = all.firstWhere((p) => p.id == 118);
    expect(attitude.title, 'Attitude Super Leaves Hand Soap');
    expect(attitude.price, 139000);
    expect(attitude.category, 'Body Care');

    // Verify ProductModel.fromJson normalizes raw USD prices into clean Rupiah
    final fromApiDior = ProductModel.fromJson({
      'id': 8,
      'title': "Dior J'adore",
      'category': 'fragrances',
      'price': 89.99,
      'thumbnail': "https://cdn.dummyjson.com/product-images/fragrances/dior-j'adore/thumbnail.webp",
    });
    expect(fromApiDior.price, 1250000);
    expect(fromApiDior.category, 'Parfum');

    final fromApiAttitude = ProductModel.fromJson({
      'id': 118,
      'title': 'Attitude Super Leaves Hand Soap',
      'category': 'skin-care',
      'price': 8.99,
      'thumbnail': 'https://cdn.dummyjson.com/product-images/skin-care/attitude-super-leaves-hand-soap/thumbnail.webp',
    });
    expect(fromApiAttitude.price, 139000);
    expect(fromApiAttitude.category, 'Body Care');
  });

  test('CurrencyHelper.formatRupiah formats Indonesian Rupiah without decimals', () {
    expect(CurrencyHelper.formatRupiah(9000), 'Rp9.000');
    expect(CurrencyHelper.formatRupiah(49000), 'Rp49.000');
    expect(CurrencyHelper.formatRupiah(125000), 'Rp125.000');
    expect(CurrencyHelper.formatRupiah(250000), 'Rp250.000');
    expect(CurrencyHelper.formatRupiah(1250000), 'Rp1.250.000');
    expect(CurrencyHelper.formatRupiah(2014845), 'Rp2.014.845');
  });

  testWidgets('LoginScreen displays brand logo asset with BoxFit.contain and preserves layout', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();

    expect(find.text('GLOW BEAUTY'), findsOneWidget);
    expect(find.text('Kosmetik & Produk Perawatan Kulit Pilihan'), findsOneWidget);
    expect(find.text('Masuk Sekarang'), findsOneWidget);
    expect(find.text('Daftar di Sini'), findsOneWidget);

    final imageFinder = find.byType(Image);
    expect(imageFinder, findsOneWidget);
    final imgWidget = tester.widget<Image>(imageFinder);
    expect(imgWidget.fit, BoxFit.contain);
    expect((imgWidget.image as AssetImage).assetName, 'assets/images/logo.png');
  });

  testWidgets('SplashScreen displays brand logo asset and navigates safely', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    expect(find.text('GLOW BEAUTY STORE'), findsOneWidget);
    final imageFinder = find.byType(Image);
    expect(imageFinder, findsOneWidget);
    final imgWidget = tester.widget<Image>(imageFinder);
    expect(imgWidget.fit, BoxFit.contain);
    expect((imgWidget.image as AssetImage).assetName, 'assets/images/logo.png');

    // Pump past the 1600ms splash delay so no pending timer remains
    await tester.pump(const Duration(milliseconds: 2000));
  });
}
