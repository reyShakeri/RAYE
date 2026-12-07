import 'package:flutter_test/flutter_test.dart';
import 'package:raye/products/product_model.dart';

void main() {
  group('Product discount mapping', () {
    test('derives discount when only discount_price is edited in MySQL', () {
      final product = Product.fromMap(<String, dynamic>{
        'id': 101,
        'name': 'Test product',
        'price': 100,
        'discount_price': 75,
        'discount_percentage': 0,
      });

      expect(product.hasDiscount, isTrue);
      expect(product.effectivePrice, 75);
      expect(product.effectiveOffPercentage, 25);
    });

    test('supports the Java socket response field names', () {
      final product = Product.fromMap(<String, dynamic>{
        'id': 102,
        'name': 'Socket product',
        'price': 200,
        'disPrice': 150,
        'offPercentage': 0,
      });

      expect(product.hasDiscount, isTrue);
      expect(product.effectivePrice, 150);
      expect(product.effectiveOffPercentage, 25);
    });

    test('does not show a discount when sale price is not lower', () {
      final samePrice = Product.fromMap(<String, dynamic>{
        'id': 103,
        'name': 'No discount',
        'price': 100,
        'discount_price': 100,
        'discount_percentage': 30,
      });
      final zeroSalePrice = Product.fromMap(<String, dynamic>{
        'id': 104,
        'name': 'Invalid sale price',
        'price': 100,
        'discount_price': 0,
        'discount_percentage': 30,
      });

      expect(samePrice.hasDiscount, isFalse);
      expect(samePrice.effectivePrice, 100);
      expect(samePrice.effectiveOffPercentage, 0);
      expect(zeroSalePrice.hasDiscount, isFalse);
      expect(zeroSalePrice.effectivePrice, 100);
    });
  });
}
