import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raye/products/inventory_provider.dart';
import 'package:raye/products/product_model.dart';
import 'package:raye/theme/theme_mode_provider.dart';

Product makeProduct({
  int id = 1,
  int stock = 5,
  int quantity = 1,
  double price = 10,
}) {
  return Product(
    id: id,
    name: 'Test Product $id',
    brand: 'RAYE',
    price: price,
    disPrice: price,
    offPercentage: 0,
    category: 'Test',
    rating: 4,
    ratingCount: 2,
    sold: 3,
    stock: stock,
    imageUrl: 'assets/test.png',
    description: 'Test description',
    quantity: quantity,
  );
}

void main() {
  group('InventoryProvider', () {
    test('replaces catalogue stock with the latest product data', () {
      final first = makeProduct(stock: 5);
      final inventory = InventoryProvider(products: [first]);

      expect(inventory.stockFor(first.id), 5);
      inventory.replaceProducts([first.copyWith(stock: 2)]);
      expect(inventory.stockFor(first.id), 2);
    });

    test('updates the average rating using the existing rating count', () {
      final product = makeProduct();
      final inventory = InventoryProvider(products: [product]);
      inventory.addRating(product.id, 5);

      expect(inventory.ratingFor(product.id), closeTo(4.333333, 0.00001));
      expect(inventory.ratingFor(999), 0);
    });
  });

  group('ThemeModeProvider', () {
    test('switches between light, dark and system theme', () {
      final provider = ThemeModeProvider();
      expect(provider.themeMode, ThemeMode.system);
      provider.setDarkMode(true);
      expect(provider.themeMode, ThemeMode.dark);
      provider.setDarkMode(false);
      expect(provider.themeMode, ThemeMode.light);
      provider.useSystemTheme();
      expect(provider.themeMode, ThemeMode.system);
    });
  });
}
