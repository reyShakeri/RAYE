import 'package:flutter/foundation.dart';

import '../../common/helper/error_message.dart';
import '../Auth/auth_provider.dart';

/// Account presentation state mirrored from the authenticated Java user file.
/// Address and subscription mutations are always sent to the server first.
class AccountProvider extends ChangeNotifier {
  AccountProvider({required AuthProvider authProvider})
      : _authProvider = authProvider {
    _authProvider.addListener(_handleAuthChanged);
    _applyUser(_authProvider.currentUser, notify: false);
  }

  final AuthProvider _authProvider;
  String _name = 'RAYE User';
  String _email = '';
  bool _isPremium = false;
  String? _subscriptionExpiresAt;
  String? _subscriptionPlan;
  final List<String> _addresses = <String>[];
  String? _defaultAddress;
  String? _lastError;

  String get name => _name;
  String get email => _email;
  bool get isPremium {
    if (!_isPremium) return false;
    final expiry = _subscriptionExpiresAt;
    if (expiry == null || expiry.isEmpty) return true;
    final parsed = DateTime.tryParse(expiry);
    return parsed != null && parsed.isAfter(DateTime.now());
  }
  String? get subscriptionExpiresAt => _subscriptionExpiresAt;
  String? get subscriptionPlan => _subscriptionPlan;
  String? get lastError => _lastError;
  List<String> get addresses => List<String>.unmodifiable(_addresses);
  String? get defaultAddress => _defaultAddress;

  void _handleAuthChanged() => _applyUser(_authProvider.currentUser);

  void _applyUser(AuthUser? user, {bool notify = true}) {
    if (user == null) {
      _name = 'RAYE User';
      _email = '';
      _isPremium = false;
      _subscriptionExpiresAt = null;
      _subscriptionPlan = null;
      _addresses.clear();
      _defaultAddress = null;
    } else {
      _name = user.username;
      _email = user.email;
      _isPremium = user.isPremium;
      _subscriptionExpiresAt = user.subscriptionExpiresAt;
      _subscriptionPlan = user.subscriptionPlan;
      _addresses
        ..clear()
        ..addAll(user.addresses);
      _defaultAddress = user.defaultAddress;
    }
    if (notify) notifyListeners();
  }

  Future<void> refreshFromServer() async {
    await _authProvider.refreshProfile();
  }

  void updateProfile({required String name, required String email}) {
    final normalizedName = name.trim();
    final normalizedEmail = email.trim();
    if (normalizedName.isEmpty || normalizedEmail.isEmpty) return;
    _name = normalizedName;
    _email = normalizedEmail;
    notifyListeners();
  }

  Future<bool> addAddress(String address, {bool makeDefault = true}) async {
    final normalizedAddress = address.trim();
    if (normalizedAddress.length < 8) return false;
    _lastError = null;
    try {
      await _authProvider.addAddress(
        normalizedAddress,
        makeDefault: makeDefault,
      );
      return true;
    } catch (error) {
      _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not update your account. Please try again.',
      );
      notifyListeners();
      return false;
    }
  }

  Future<bool> setDefaultAddress(String address) async {
    _lastError = null;
    try {
      await _authProvider.setDefaultAddress(address);
      return true;
    } catch (error) {
      _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not update your account. Please try again.',
      );
      notifyListeners();
      return false;
    }
  }

  Future<bool> removeAddress(String address) async {
    _lastError = null;
    try {
      await _authProvider.removeAddress(address);
      return true;
    } catch (error) {
      _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not update your account. Please try again.',
      );
      notifyListeners();
      return false;
    }
  }

  /// Called after the subscription API succeeds; the AuthProvider already
  /// contains the server-confirmed subscription state.
  void activatePremium() => _applyUser(_authProvider.currentUser);

  void clearSessionState() {
    _lastError = null;
    _applyUser(null);
  }

  @override
  void dispose() {
    _authProvider.removeListener(_handleAuthChanged);
    super.dispose();
  }
}
