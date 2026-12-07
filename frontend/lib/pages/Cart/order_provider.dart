import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../common/helper/error_message.dart';
import '../../pages/Auth/auth_provider.dart';
import '../../products/product_model.dart';
import '../../services/raye_socket_client.dart';

class StoreOrder {
  final String id;
  final int orderId;
  final String status;
  final DateTime createdAt;
  final List<Product> items;
  final double subtotal;
  final double shippingFee;
  final double total;
  final String shippingAddress;

  StoreOrder({
    required this.id,
    required this.orderId,
    required this.status,
    required this.createdAt,
    required List<Product> items,
    required this.subtotal,
    required this.shippingFee,
    required this.total,
    required this.shippingAddress,
  }) : items = List<Product>.unmodifiable(
          items.map((product) => product.copyWith()).toList(),
        );

  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);

  factory StoreOrder.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'];
    final items = rawItems is Iterable
        ? rawItems.whereType<Map>().map((raw) {
            final item = Map<String, dynamic>.from(raw);
            final unitPrice = _asDouble(item['unitPrice'] ?? item['unit_price']);
            return Product(
              id: _asInt(item['productId'] ?? item['product_id']),
              name: item['name']?.toString() ?? 'Product',
              brand: '',
              price: unitPrice,
              disPrice: unitPrice,
              offPercentage: 0,
              category: '',
              rating: 0,
              sold: 0,
              stock: 0,
              imageUrl: '',
              description: '',
              quantity: _asInt(item['quantity'], fallback: 1),
            );
          }).toList()
        : <Product>[];

    return StoreOrder(
      id: map['id']?.toString() ?? map['orderCode']?.toString() ?? '',
      orderId: _asInt(map['orderId']),
      status: map['status']?.toString() ?? 'PAID',
      createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? '') ?? DateTime.now(),
      items: items,
      subtotal: _asDouble(map['subtotal']),
      shippingFee: _asDouble(map['shippingFee'] ?? map['shipping_fee']),
      total: _asDouble(map['total']),
      shippingAddress: map['shippingAddress']?.toString() ?? '',
    );
  }

  static int _asInt(dynamic value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

/// Durable order history and server-authoritative checkout operations.
class OrderProvider extends ChangeNotifier {
  OrderProvider({
    RayeSocketClient? client,
    AuthProvider? authProvider,
    String? Function()? tokenProvider,
  })  : _client = client ?? RayeSocketClient(),
        _authProvider = authProvider,
        _tokenProvider = tokenProvider ?? (() => authProvider?.sessionToken) {
    _authProvider?.addListener(_handleAuthChanged);
    _lastToken = _tokenProvider();
    if (_lastToken != null) unawaited(loadOrders());
  }

  final RayeSocketClient _client;
  final AuthProvider? _authProvider;
  final String? Function() _tokenProvider;
  final List<StoreOrder> _orders = <StoreOrder>[];

  String? _lastToken;
  bool _isLoading = false;
  bool _reloadRequested = false;
  String? _lastError;

  List<StoreOrder> get orders => List<StoreOrder>.unmodifiable(_orders);
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  void _handleAuthChanged() {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      _lastToken = null;
      _orders.clear();
      _lastError = null;
      notifyListeners();
      return;
    }
    if (token != _lastToken) {
      _lastToken = token;
      unawaited(loadOrders());
    }
  }

  Future<StoreOrder> checkout({
    required String checkoutId,
    required String cardNumber,
    required String paymentPin,
    required String shippingAddress,
    required double expectedTotal,
  }) async {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      throw const RayeApiException(
        code: 'UNAUTHORIZED',
        message: 'Please sign in again before placing an order.',
      );
    }

    final data = await _client.request(
      'orders.checkout',
      token: token,
      payload: <String, dynamic>{
        'checkoutId': checkoutId,
        'cardNumber': cardNumber,
        'paymentPin': paymentPin,
        'shippingAddress': shippingAddress,
        'expectedTotal': expectedTotal,
      },
    );
    if (data is! Map) {
      throw const RayeSocketException('The server returned an invalid order response.');
    }
    if (token != _tokenProvider()) {
      throw const RayeApiException(
        code: 'SESSION_CHANGED',
        message: 'Your session changed while checkout was processing. Sign in again to review the order.',
      );
    }
    final order = StoreOrder.fromMap(Map<String, dynamic>.from(data));
    if (_isLoading) _reloadRequested = true;
    _orders.removeWhere((item) => item.id == order.id);
    _orders.insert(0, order);
    _lastError = null;
    notifyListeners();
    return order;
  }

  Future<void> loadOrders() async {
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
      final data = await _client.request('orders.list', token: token);
      if (data is! Iterable) {
        throw const FormatException('The server returned an invalid order history.');
      }
      final loaded = data.whereType<Map>().map((item) {
        return StoreOrder.fromMap(Map<String, dynamic>.from(item));
      }).toList();
      if (token == _tokenProvider()) {
        _orders
          ..clear()
          ..addAll(loaded);
      }
    } catch (error) {
      if (token == _tokenProvider()) {
        _lastError = rayeErrorMessage(
          error,
          fallback: 'Could not load your order history. Please try again.',
        );
      }
    } finally {
      _isLoading = false;
      notifyListeners();
      if (_reloadRequested) {
        _reloadRequested = false;
        if (_tokenProvider() != null) unawaited(loadOrders());
      }
    }
  }

  void clear() {
    if (_orders.isEmpty) return;
    _orders.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _authProvider?.removeListener(_handleAuthChanged);
    unawaited(_client.close());
    super.dispose();
  }
}
