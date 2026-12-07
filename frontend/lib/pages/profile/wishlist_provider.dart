import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../common/helper/error_message.dart';
import '../../pages/Auth/auth_provider.dart';
import '../../products/product_catalog_provider.dart';
import '../../products/product_model.dart';

/// User-specific wishlist persisted in the Java user text file.
class WishlistProvider extends ChangeNotifier {
  WishlistProvider({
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
  final List<Product> _wishlist = <Product>[];
  String? _lastToken;
  bool _isLoading = false;
  String? _lastError;

  List<Product> get wishlist => List<Product>.unmodifiable(_wishlist);
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  bool containsProduct(int productId) =>
      _wishlist.any((product) => product.id == productId);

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
      final ids = await _authProvider.savedProductIds('WISHLIST');
      final products = await _catalogProvider.fetchProductsByIds(ids);
      if (token == _authProvider.sessionToken) {
        _wishlist
          ..clear()
          ..addAll(products);
      }
    } catch (error) {
      if (token == _authProvider.sessionToken) _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not update your wishlist. Please try again.',
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  bool addToWishlist(Product product) {
    if (containsProduct(product.id)) return false;
    _wishlist.add(product.copyWith());
    notifyListeners();
    unawaited(_persistAdd(product));
    return true;
  }

  Future<void> _persistAdd(Product product) async {
    try {
      await _authProvider.updateSavedProduct(
        collection: 'WISHLIST', productId: product.id, add: true,
      );
    } catch (error) {
      _wishlist.removeWhere((item) => item.id == product.id);
      _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not update your wishlist. Please try again.',
      );
      notifyListeners();
    }
  }

  void removeFromWishlist(Product product) => removeById(product.id);

  void removeById(int productId) {
    final index = _wishlist.indexWhere((product) => product.id == productId);
    if (index < 0) return;
    final removed = _wishlist.removeAt(index);
    notifyListeners();
    unawaited(_persistRemove(removed));
  }

  Future<void> _persistRemove(Product removed) async {
    try {
      await _authProvider.updateSavedProduct(
        collection: 'WISHLIST', productId: removed.id, add: false,
      );
    } catch (error) {
      if (!containsProduct(removed.id)) _wishlist.add(removed);
      _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not update your wishlist. Please try again.',
      );
      notifyListeners();
    }
  }

  /// Clears only local session state; it never deletes the server-side list.
  void clear() {
    if (_wishlist.isEmpty) return;
    _wishlist.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _authProvider.removeListener(_handleAuthChanged);
    super.dispose();
  }
}
