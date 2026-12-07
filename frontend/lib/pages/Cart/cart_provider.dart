import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../common/helper/error_message.dart';

import '../../pages/Auth/auth_provider.dart';
import '../../products/product_model.dart';
import '../../services/raye_socket_client.dart';

/// The authenticated user's cart is stored in MySQL by the Java server.
/// Local state is only a UI snapshot; the server validates quantity and stock.
class CartProvider extends ChangeNotifier {
  CartProvider({
    RayeSocketClient? client,
    AuthProvider? authProvider,
    String? Function()? tokenProvider,
  })  : _client = client ?? RayeSocketClient(),
        _authProvider = authProvider,
        _tokenProvider = tokenProvider ?? (() => authProvider?.sessionToken) {
    _authProvider?.addListener(_handleAuthChanged);
    _lastToken = _tokenProvider();
    if (_lastToken != null) unawaited(loadFromServer());
  }

  final RayeSocketClient _client;
  final AuthProvider? _authProvider;
  final String? Function() _tokenProvider;
  final List<Product> _cart = <Product>[];

  String? _lastToken;
  bool _isLoading = false;
  bool _reloadRequested = false;
  String? _lastError;

  List<Product> get cart => List<Product>.unmodifiable(_cart);
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  double get totalPrice => _cart.fold(
        0.0,
        (total, product) => total + product.effectivePrice * product.quantity,
      );

  void _handleAuthChanged() {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      _lastToken = null;
      _cart.clear();
      _lastError = null;
      notifyListeners();
      return;
    }
    if (token != _lastToken) {
      _lastToken = token;
      unawaited(loadFromServer());
    }
  }

  Future<void> loadFromServer() async {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) return;
    if (_isLoading) {
      _reloadRequested = true;
      return;
    }

    _isLoading = true;
    _lastError = null;
    notifyListeners();
    try {
      final data = await _client.request('cart.get', token: token);
      if (token == _tokenProvider()) _replaceFromServer(data);
    } catch (error) {
      if (token == _tokenProvider()) _lastError = rayeErrorMessage(
          error,
          fallback: 'Could not load your cart. Please try again.',
        );
    } finally {
      _isLoading = false;
      notifyListeners();
      if (_reloadRequested) {
        _reloadRequested = false;
        if (_tokenProvider() != null) unawaited(loadFromServer());
      }
    }
  }

  /// Adds an item on the server. Returns false and exposes [lastError] if the
  /// server rejects it (for example, because stock has changed).
  Future<bool> addToCart(Product product, {int? availableStock}) async {
    final token = _tokenProvider();
    if (availableStock != null && availableStock <= 0) {
      _lastError = 'This product is currently out of stock.';
      notifyListeners();
      return false;
    }
    if (token == null || token.isEmpty) {
      _lastError = 'Sign in to save items in your cart.';
      notifyListeners();
      return false;
    }

    try {
      if (_isLoading) _reloadRequested = true;
      final data = await _client.request(
        'cart.add',
        token: token,
        payload: <String, dynamic>{
          'productId': product.id,
          'quantity': product.quantity,
        },
      );
      if (token != _tokenProvider()) return false;
      _replaceFromServer(data);
      _lastError = null;
      notifyListeners();
      return true;
    } catch (error) {
      _lastError = rayeErrorMessage(
          error,
          fallback: 'Could not update your cart. Please try again.',
        );
      notifyListeners();
      return false;
    }
  }

  Future<bool> removeFromCart(Product product) async {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) return false;
    try {
      if (_isLoading) _reloadRequested = true;
      final data = await _client.request(
        'cart.remove',
        token: token,
        payload: <String, dynamic>{'productId': product.id},
      );
      if (token != _tokenProvider()) return false;
      _replaceFromServer(data);
      _lastError = null;
      notifyListeners();
      return true;
    } catch (error) {
      _lastError = rayeErrorMessage(
          error,
          fallback: 'Could not update your cart. Please try again.',
        );
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateQuantity(int productId, int quantity) async {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) return false;
    if (quantity <= 0) {
      final index = _cart.indexWhere((item) => item.id == productId);
      return index < 0 ? false : removeFromCart(_cart[index]);
    }
    try {
      if (_isLoading) _reloadRequested = true;
      final data = await _client.request(
        'cart.update',
        token: token,
        payload: <String, dynamic>{
          'productId': productId,
          'quantity': quantity,
        },
      );
      if (token != _tokenProvider()) return false;
      _replaceFromServer(data);
      _lastError = null;
      notifyListeners();
      return true;
    } catch (error) {
      _lastError = rayeErrorMessage(
          error,
          fallback: 'Could not update your cart. Please try again.',
        );
      notifyListeners();
      return false;
    }
  }

  /// Clears only the in-memory snapshot. Successful checkout clears MySQL in
  /// the same transaction that writes the order; sign-out must not erase it.
  void clearCart() {
    if (_cart.isEmpty) return;
    _cart.clear();
    notifyListeners();
  }

  Future<bool> clearRemoteCart() async {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) return false;
    try {
      if (_isLoading) _reloadRequested = true;
      await _client.request('cart.clear', token: token);
      if (token != _tokenProvider()) return false;
      _cart.clear();
      _lastError = null;
      notifyListeners();
      return true;
    } catch (error) {
      _lastError = rayeErrorMessage(
          error,
          fallback: 'Could not update your cart. Please try again.',
        );
      notifyListeners();
      return false;
    }
  }

  void _replaceFromServer(dynamic data) {
    if (data is! Iterable) {
      throw const FormatException('The server returned an invalid cart list.');
    }
    final products = data.whereType<Map>().map((item) {
      return Product.fromMap(Map<String, dynamic>.from(item));
    }).toList(growable: false);
    _cart
      ..clear()
      ..addAll(products);
  }

  @override
  void dispose() {
    _authProvider?.removeListener(_handleAuthChanged);
    unawaited(_client.close());
    super.dispose();
  }
}
