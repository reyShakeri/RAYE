import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../services/raye_socket_client.dart';

class AuthUser {
  const AuthUser({
    required this.userId,
    required this.username,
    required this.email,
    this.subscriptionType = 'NORMAL',
    this.subscriptionExpiresAt,
    this.subscriptionPlan,
    this.purchasedProductIds = const <String>[],
    this.addresses = const <String>[],
    this.defaultAddress,
    this.wishlistProductIds = const <String>[],
    this.nextPurchaseProductIds = const <String>[],
  });

  final String userId;
  final String username;
  final String email;
  final String subscriptionType;
  final String? subscriptionExpiresAt;
  final String? subscriptionPlan;
  final List<String> purchasedProductIds;
  final List<String> addresses;
  final String? defaultAddress;
  final List<String> wishlistProductIds;
  final List<String> nextPurchaseProductIds;

  bool get isPremium {
    if (subscriptionType.toUpperCase() != 'PREMIUM') return false;
    final expiry = subscriptionExpiresAt;
    if (expiry == null || expiry.isEmpty) return true;
    final parsed = DateTime.tryParse(expiry);
    return parsed != null && parsed.isAfter(DateTime.now());
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final purchasedIds = json['purchasedProductIds'];
    final rawAddresses = json['addresses'];
    final rawWishlist = json['wishlistProductIds'];
    final rawNextPurchase = json['nextPurchaseProductIds'];
    return AuthUser(
      userId: json['userId']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      subscriptionType: json['subscriptionType']?.toString() ?? 'NORMAL',
      subscriptionExpiresAt: json['subscriptionExpiresAt']?.toString(),
      subscriptionPlan: json['subscriptionPlan']?.toString(),
      purchasedProductIds: _stringList(purchasedIds),
      addresses: _stringList(rawAddresses),
      defaultAddress: json['defaultAddress']?.toString(),
      wishlistProductIds: _stringList(rawWishlist),
      nextPurchaseProductIds: _stringList(rawNextPurchase),
    );
  }

  AuthUser copyWith({
    String? subscriptionType,
    String? subscriptionExpiresAt,
    String? subscriptionPlan,
  }) {
    return AuthUser(
      userId: userId,
      username: username,
      email: email,
      subscriptionType: subscriptionType ?? this.subscriptionType,
      subscriptionExpiresAt: subscriptionExpiresAt ?? this.subscriptionExpiresAt,
      subscriptionPlan: subscriptionPlan ?? this.subscriptionPlan,
      purchasedProductIds: purchasedProductIds,
      addresses: addresses,
      defaultAddress: defaultAddress,
      wishlistProductIds: wishlistProductIds,
      nextPurchaseProductIds: nextPurchaseProductIds,
    );
  }

  static List<String> _stringList(dynamic value) => value is List
      ? value.map((item) => item.toString()).toList(growable: false)
      : const <String>[];
}

/// Authentication state backed by the Java TCP socket server.
/// Session tokens remain in memory and are invalidated when the server restarts.
class AuthProvider extends ChangeNotifier {
  AuthProvider({RayeSocketClient? client})
      : _client = client ?? RayeSocketClient();

  final RayeSocketClient _client;
  AuthUser? _currentUser;
  String? _sessionToken;

  AuthUser? get currentUser => _currentUser;
  String? get sessionToken => _sessionToken;
  bool get isAuthenticated => _sessionToken != null && _currentUser != null;

  Future<void> checkServerConnection() async {
    await _client.request('health.ping');
  }

  Future<AuthUser> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final data = await _client.request(
      'auth.register',
      payload: <String, dynamic>{
        'username': username.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
      },
    );
    return AuthUser.fromJson(_asMap(data));
  }

  Future<AuthUser> signIn({
    required String identifier,
    required String password,
  }) async {
    final data = _asMap(
      await _client.request(
        'auth.login',
        payload: <String, dynamic>{
          'identifier': identifier.trim(),
          'password': password,
        },
      ),
    );

    final token = data['sessionToken']?.toString();
    final userData = data['user'];
    if (token == null || token.isEmpty || userData is! Map) {
      throw const RayeSocketException(
        'The server returned an incomplete login response.',
      );
    }

    _sessionToken = token;
    _currentUser = AuthUser.fromJson(Map<String, dynamic>.from(userData));
    notifyListeners();
    return _currentUser!;
  }

  Future<AuthUser> updateProfile({
    required String username,
    required String email,
  }) async {
    final token = _requireToken();
    final data = await _client.request(
      'account.update',
      token: token,
      payload: <String, dynamic>{
        'username': username.trim(),
        'email': email.trim().toLowerCase(),
      },
    );
    _ensureSameSession(token);
    _currentUser = AuthUser.fromJson(_asMap(data));
    notifyListeners();
    return _currentUser!;
  }

  Future<AuthUser> refreshProfile() async {
    final token = _requireToken();
    final data = await _client.request('account.profile', token: token);
    _ensureSameSession(token);
    _currentUser = AuthUser.fromJson(_asMap(data));
    notifyListeners();
    return _currentUser!;
  }

  Future<AuthUser> addAddress(String address, {bool makeDefault = true}) async {
    final token = _requireToken();
    final data = await _client.request(
      'account.address.add',
      token: token,
      payload: <String, dynamic>{'address': address.trim(), 'makeDefault': makeDefault},
    );
    _ensureSameSession(token);
    _currentUser = AuthUser.fromJson(_asMap(data));
    notifyListeners();
    return _currentUser!;
  }

  Future<AuthUser> removeAddress(String address) async {
    final token = _requireToken();
    final data = await _client.request(
      'account.address.remove',
      token: token,
      payload: <String, dynamic>{'address': address},
    );
    _ensureSameSession(token);
    _currentUser = AuthUser.fromJson(_asMap(data));
    notifyListeners();
    return _currentUser!;
  }

  Future<AuthUser> setDefaultAddress(String address) async {
    final token = _requireToken();
    final data = await _client.request(
      'account.address.default',
      token: token,
      payload: <String, dynamic>{'address': address},
    );
    _ensureSameSession(token);
    _currentUser = AuthUser.fromJson(_asMap(data));
    notifyListeners();
    return _currentUser!;
  }

  Future<List<int>> savedProductIds(String collection) async {
    final token = _requireToken();
    final data = await _client.request(
      'account.saved.list',
      token: token,
      payload: <String, dynamic>{'collection': collection},
    );
    _ensureSameSession(token);
    if (data is! Iterable) return <int>[];
    return data.map((value) => int.tryParse(value.toString())).whereType<int>().toList();
  }

  Future<AuthUser> updateSavedProduct({
    required String collection,
    required int productId,
    required bool add,
  }) async {
    final token = _requireToken();
    final data = await _client.request(
      add ? 'account.saved.add' : 'account.saved.remove',
      token: token,
      payload: <String, dynamic>{'collection': collection, 'productId': productId},
    );
    _ensureSameSession(token);
    _currentUser = AuthUser.fromJson(_asMap(data));
    notifyListeners();
    return _currentUser!;
  }

  Future<Map<String, dynamic>> purchaseSubscription({
    required String checkoutId,
    required String planCode,
    required String cardNumber,
    required String paymentPin,
    required double expectedTotal,
  }) async {
    final token = _requireToken();
    final data = await _client.request(
      'subscriptions.purchase',
      token: token,
      payload: <String, dynamic>{
        'checkoutId': checkoutId,
        'planCode': planCode,
        'cardNumber': cardNumber,
        'paymentPin': paymentPin,
        'expectedTotal': expectedTotal,
      },
    );
    _ensureSameSession(token);
    final result = _asMap(data);
    final current = _currentUser;
    if (current != null) {
      _currentUser = current.copyWith(
        subscriptionType: result['subscriptionType']?.toString() ?? 'PREMIUM',
        subscriptionExpiresAt: result['subscriptionExpiresAt']?.toString() ?? result['expiresAt']?.toString(),
        subscriptionPlan: result['planCode']?.toString(),
      );
      notifyListeners();
    }
    // Refresh from the user file when possible; a successful payment response
    // is already authoritative, so a failed follow-up refresh must not turn it
    // into an apparent payment failure in the UI.
    try { await refreshProfile(); } catch (_) { }
    return result;
  }

  Future<List<Map<String, dynamic>>> subscriptionHistory() async {
    final token = _requireToken();
    final data = await _client.request('subscriptions.history', token: token);
    _ensureSameSession(token);
    if (data is! Iterable) return <Map<String, dynamic>>[];
    return data.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _client.request(
      'auth.changePassword',
      token: _requireToken(),
      payload: <String, dynamic>{
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );

    // The Java backend invalidates all active sessions after a password change.
    _clearSession();
  }

  Future<String> requestPasswordReset(String email) async {
    final data = _asMap(
      await _client.request(
        'auth.requestPasswordReset',
        payload: <String, dynamic>{'email': email.trim().toLowerCase()},
      ),
    );
    final code = data['resetCode']?.toString();
    if (code == null || code.isEmpty) {
      throw const RayeSocketException(
        'The server generated a reset code but did not expose it to the app. '
        'Check reset.exposeCode in the server configuration.',
      );
    }
    return code;
  }

  Future<void> resetPassword({
    required String email,
    required String resetCode,
    required String newPassword,
  }) async {
    await _client.request(
      'auth.resetPassword',
      payload: <String, dynamic>{
        'email': email.trim().toLowerCase(),
        'resetCode': resetCode.trim(),
        'newPassword': newPassword,
      },
    );
    _clearSession();
  }

  Future<bool> verifyPaymentPin(String pin) async {
    final data = _asMap(
      await _client.request(
        'auth.verifyPaymentPin',
        token: _requireToken(),
        payload: <String, dynamic>{'pin': pin},
      ),
    );
    return data['valid'] == true;
  }

  Future<void> signOut() async {
    final token = _sessionToken;
    try {
      if (token != null) {
        await _client.request('auth.logout', token: token);
      }
    } finally {
      _clearSession();
    }
  }

  void _ensureSameSession(String token) {
    if (token != _sessionToken) {
      throw const RayeApiException(
        code: 'SESSION_CHANGED',
        message: 'Your session changed while the request was processing. Please sign in again.',
      );
    }
  }

  String _requireToken() {
    final token = _sessionToken;
    if (token == null || token.isEmpty) {
      throw const RayeApiException(
        code: 'UNAUTHORIZED',
        message: 'Please sign in again to continue.',
      );
    }
    return token;
  }

  void _clearSession() {
    _sessionToken = null;
    _currentUser = null;
    notifyListeners();
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw const RayeSocketException(
      'The server returned data in an unexpected format.',
    );
  }

  @override
  void dispose() {
    unawaited(_client.close());
    super.dispose();
  }
}
