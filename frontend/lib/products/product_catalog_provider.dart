import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/raye_socket_client.dart';
import 'product_model.dart';

/// Loads the product catalogue from the Java socket backend.
///
/// The original in-app catalogue remains available as a fallback so the UI
/// can still be explored when MySQL or the Java server is not running.
class ProductCatalogProvider extends ChangeNotifier {
  ProductCatalogProvider({
    required List<Product> fallbackProducts,
    RayeSocketClient? client,
  })  : _fallbackProducts = List<Product>.unmodifiable(fallbackProducts),
        _products = List<Product>.unmodifiable(fallbackProducts),
        _topSelling = _sortTopSelling(fallbackProducts),
        _deals = _sortDeals(fallbackProducts),
        _categories = _deriveCategories(fallbackProducts),
        _client = client ?? RayeSocketClient();

  final List<Product> _fallbackProducts;
  final RayeSocketClient _client;

  List<Product> _products;
  List<Product> _topSelling = <Product>[];
  List<Product> _deals = <Product>[];
  List<Map<String, dynamic>> _categories = <Map<String, dynamic>>[];
  bool _isLoading = false;
  bool _reloadRequested = false;
  bool _hasRemoteCatalogue = false;
  String? _lastError;

  List<Product> get products => _products;
  List<Map<String, dynamic>> get categories => _categories;
  bool get isLoading => _isLoading;
  bool get hasRemoteCatalogue => _hasRemoteCatalogue;
  String? get lastError => _lastError;

  List<Product> get topSellingProducts => _topSelling;

  List<Product> get dealProducts => _deals;

  /// Loads the authoritative product list from MySQL.
  ///
  /// Home sections are derived from this one response. Previously four socket
  /// requests were grouped in Future.wait; one optional endpoint failure could
  /// silently discard every successful response and leave Home on mock data.
  Future<void> loadCatalogue() async {
    if (_isLoading) {
      _reloadRequested = true;
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      do {
        _reloadRequested = false;
        try {
          final data = await _client.request(
            'products.list',
            payload: const <String, dynamic>{'limit': 100, 'offset': 0},
          );

          if (data is! Iterable) {
            throw const FormatException(
              'The server response for products.list is not a product list.',
            );
          }

          final loadedProducts = _parseProducts(data);
          _products = List<Product>.unmodifiable(loadedProducts);
          _topSelling = _sortTopSelling(loadedProducts);
          _deals = _sortDeals(loadedProducts);
          _categories = _deriveCategories(loadedProducts);
          _hasRemoteCatalogue = true;
          _lastError = null;
        } catch (error) {
          _hasRemoteCatalogue = false;
          _lastError = error.toString();
          _products = _fallbackProducts;
          _topSelling = _sortTopSelling(_fallbackProducts);
          _deals = _sortDeals(_fallbackProducts);
          _categories = _deriveCategories(_fallbackProducts);
        }
      } while (_reloadRequested);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  static List<Product> _sortTopSelling(Iterable<Product> source) {
    final result = List<Product>.from(source)
      ..sort((a, b) => b.sold.compareTo(a.sold));
    return result;
  }

  static List<Product> _sortDeals(Iterable<Product> source) {
    final result = source.where((product) => product.hasDiscount).toList()
      ..sort(
        (a, b) => b.effectiveOffPercentage.compareTo(a.effectiveOffPercentage),
      );
    return result;
  }

  static List<Map<String, dynamic>> _deriveCategories(
    Iterable<Product> source,
  ) {
    final counts = <String, int>{};
    for (final product in source) {
      final category = product.category.trim();
      if (category.isNotEmpty) {
        counts.update(category, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    return counts.entries
        .map(
          (entry) => <String, dynamic>{
            'name': entry.key,
            'productCount': entry.value,
          },
        )
        .toList()
      ..sort(
        (a, b) => a['name'].toString().compareTo(b['name'].toString()),
      );
  }

  /// Resolves saved product IDs against the current MySQL catalogue.
  /// If a product was removed remotely, it is omitted rather than replaced by stale demo data.
  Future<List<Product>> fetchProductsByIds(List<int> productIds) async {
    if (productIds.isEmpty) return <Product>[];
    final resolved = await Future.wait(productIds.map((id) async {
      try {
        final data = await _client.request(
          'products.get',
          payload: <String, dynamic>{'productId': id},
        );
        if (data is Map) return Product.fromMap(Map<String, dynamic>.from(data));
      } catch (_) {
        // Missing or unavailable products are skipped in persisted saved lists.
      }
      return null;
    }));
    final byId = <int, Product>{
      for (final product in resolved.whereType<Product>()) product.id: product,
    };
    return productIds.map((id) => byId[id]).whereType<Product>().toList();
  }

  /// Searches the server catalogue; falls back to local sample data on error.
  Future<List<Product>> searchProducts(String query) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return <Product>[];

    try {
      final data = await _client.request(
        'products.search',
        payload: <String, dynamic>{
          'query': normalized,
          'limit': 100,
          'offset': 0,
        },
      );
      return _parseProducts(data);
    } catch (_) {
      final value = normalized.toLowerCase();
      return _fallbackProducts.where((product) {
        return product.name.toLowerCase().contains(value) ||
            product.brand.toLowerCase().contains(value) ||
            product.category.toLowerCase().contains(value);
      }).toList();
    }
  }

  /// Loads products for one exact database category name.
  Future<List<Product>> loadCategoryProducts(String category) async {
    try {
      final data = await _client.request(
        'products.list',
        payload: <String, dynamic>{
          'category': category,
          'limit': 100,
          'offset': 0,
        },
      );
      return _parseProducts(data);
    } catch (_) {
      return _fallbackProducts
          .where(
            (product) =>
                product.category.toLowerCase() == category.toLowerCase(),
          )
          .toList();
    }
  }

  /// Fetches the full product record, including reviews, from the server.
  Future<Product?> fetchProductDetails(int productId) async {
    try {
      final data = await _client.request(
        'products.get',
        payload: <String, dynamic>{'productId': productId},
      );
      if (data is! Map) return null;
      final product = Product.fromMap(Map<String, dynamic>.from(data));
      _upsertProduct(product);
      notifyListeners();
      return product;
    } catch (_) {
      return null;
    }
  }

  void _upsertProduct(Product product) {
    _products = _replaceInList(_products, product, addIfMissing: true);
    _topSelling = _sortTopSelling(_products);
    _deals = _sortDeals(_products);
    _categories = _deriveCategories(_products);
  }

  static List<Product> _replaceInList(
    List<Product> source,
    Product product, {
    bool addIfMissing = false,
  }) {
    final result = List<Product>.from(source);
    final index = result.indexWhere((item) => item.id == product.id);
    if (index >= 0) {
      result[index] = product;
    } else if (addIfMissing) {
      result.add(product);
    }
    return result;
  }

  static List<Product> _parseProducts(dynamic value) {
    if (value is! Iterable) return <Product>[];
    return value.whereType<Map>().map((item) {
      return Product.fromMap(Map<String, dynamic>.from(item));
    }).toList();
  }

  @override
  void dispose() {
    unawaited(_client.close());
    super.dispose();
  }
}
