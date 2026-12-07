import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../common/helper/error_message.dart';
import '../Auth/auth_provider.dart';
import '../../products/product_catalog_provider.dart';
import '../../products/product_model.dart';

/// User-specific Save for Later list persisted in the Java user text file.
class NextPurchaseProvider extends ChangeNotifier {
  NextPurchaseProvider({
    required AuthProvider authProvider,
    required ProductCatalogProvider catalogProvider,
  })  : _authProvider = authProvider,
        _catalogProvider = catalogProvider {
    _authProvider.addListener(_handleAuthChanged);
    _lastToken = _authProvider.sessionToken;
    if (_lastToken != null) unawaited(loadFromServer());
  }

  final AuthProvider _authProvider;
  final ProductCatalogProvider _catalogProvider;
  final List<Product> _products = <Product>[];
  String? _lastToken;
  bool _isLoading = false;
  String? _lastError;

  List<Product> get products => List<Product>.unmodifiable(_products);
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  bool contains(int productId) => _products.any((product) => product.id == productId);

  void _handleAuthChanged() {
    final token = _authProvider.sessionToken;
    if (token == null || token.isEmpty) {
      _lastToken = null;
      clear();
      _lastError = null;
      return;
    }
    if (token != _lastToken) {
      _lastToken = token;
      unawaited(loadFromServer());
    }
  }

  Future<void> loadFromServer() async {
    final token = _authProvider.sessionToken;
    if (token == null || token.isEmpty || _isLoading) return;
    _isLoading = true;
    _lastError = null;
    notifyListeners();
    try {
      final ids = await _authProvider.savedProductIds('NEXT_PURCHASE');
      final products = await _catalogProvider.fetchProductsByIds(ids);
      if (token == _authProvider.sessionToken) {
        _products
          ..clear()
          ..addAll(products.map((product) => product.copyWith(quantity: 1)));
      }
    } catch (error) {
      if (token == _authProvider.sessionToken) _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not update your saved list. Please try again.',
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  bool add(Product product) {
    if (contains(product.id)) return false;
    final saved = product.copyWith(quantity: 1);
    _products.add(saved);
    notifyListeners();
    unawaited(_persistAdd(saved));
    return true;
  }

  Future<void> _persistAdd(Product product) async {
    try {
      await _authProvider.updateSavedProduct(
        collection: 'NEXT_PURCHASE', productId: product.id, add: true,
      );
    } catch (error) {
      _products.removeWhere((item) => item.id == product.id);
      _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not update your saved list. Please try again.',
      );
      notifyListeners();
    }
  }

  void remove(int productId) {
    final index = _products.indexWhere((product) => product.id == productId);
    if (index < 0) return;
    final removed = _products.removeAt(index);
    notifyListeners();
    unawaited(_persistRemove(removed));
  }

  Future<void> _persistRemove(Product removed) async {
    try {
      await _authProvider.updateSavedProduct(
        collection: 'NEXT_PURCHASE', productId: removed.id, add: false,
      );
    } catch (error) {
      if (!contains(removed.id)) _products.add(removed);
      _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not update your saved list. Please try again.',
      );
      notifyListeners();
    }
  }

  /// Clears only local session state; it never deletes the server-side list.
  void clear() {
    if (_products.isEmpty) return;
    _products.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _authProvider.removeListener(_handleAuthChanged);
    super.dispose();
  }
}
