import 'package:flutter/foundation.dart';

import 'product_model.dart';

/// Keeps the latest catalogue stock and sales snapshot available to the UI.
/// Checkout stock is refreshed from the server after a committed order.
class InventoryProvider extends ChangeNotifier {
  InventoryProvider({required List<Product> products})
      : _products = <int, Product>{
          for (final product in products) product.id: product,
        };

  final Map<int, Product> _products;

  /// Replaces the in-memory stock snapshot after the server catalogue loads.
  /// The proxy provider calls this without notifying during provider updates.
  void replaceProducts(List<Product> products, {bool notify = true}) {
    _products
      ..clear()
      ..addEntries(products.map((product) => MapEntry(product.id, product)));
    if (notify) notifyListeners();
  }

  int stockFor(int productId, {int fallback = 0}) =>
      _products[productId]?.stock ?? fallback;

  int soldFor(int productId, {int fallback = 0}) =>
      _products[productId]?.sold ?? fallback;

  double ratingFor(int productId, {double fallback = 0}) =>
      _products[productId]?.rating ?? fallback;

  void addRating(int productId, int rating) {
    if (rating < 1 || rating > 5) return;
    final product = _products[productId];
    if (product == null) return;

    final nextCount = product.ratingCount + 1;
    product.rating =
        ((product.rating * product.ratingCount) + rating) / nextCount;
    product.ratingCount = nextCount;
    notifyListeners();
  }

}
