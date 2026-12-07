import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../common/helper/error_message.dart';
import '../../common/widgets/appbar/app_bar.dart';
import '../../pages/profile/account_provider.dart';
import '../Auth/auth_provider.dart';
import '../../services/raye_socket_client.dart';
import '../../products/product_catalog_provider.dart';
import '../../theme/app_colors.dart';
import 'cart_provider.dart';
import 'order_provider.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({
    super.key,
    required this.totalAmount,
    this.isSubscription = false,
    this.subscriptionPlanCode,
    this.onPaymentSuccess,
  });

  final double totalAmount;
  final bool isSubscription;
  final String? subscriptionPlanCode;
  final VoidCallback? onPaymentSuccess;

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final TextEditingController _cardNumberController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _expiryDateController = TextEditingController();
  final TextEditingController _cvvController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  String? _errorMessage;
  bool _isProcessing = false;
  bool _addressInitialized = false;
  late final String _checkoutId;

  @override
  void initState() {
    super.initState();
    _checkoutId = List<int>.generate(16, (_) => Random.secure().nextInt(256))
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.isSubscription) {
        context.read<CartProvider>().loadFromServer();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_addressInitialized) {
      _addressController.text =
          context.read<AccountProvider>().defaultAddress ?? '';
      _addressInitialized = true;
    }
  }

  @override
  void dispose() {
    _cardNumberController.dispose();
    _pinController.dispose();
    _expiryDateController.dispose();
    _cvvController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  double _shippingFee(bool isPremium) {
    return isPremium ? 0 : 20;
  }

  Future<void> _completePayment() async {
    if (_isProcessing || _formKey.currentState?.validate() != true) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      String successMessage;
      if (widget.isSubscription) {
        final planCode = widget.subscriptionPlanCode;
        if (planCode == null || planCode.isEmpty) {
          throw const RayeApiException(
            code: 'INVALID_PLAN',
            message: 'Select a subscription plan before continuing.',
          );
        }
        final subscription = await context.read<AuthProvider>().purchaseSubscription(
              checkoutId: _checkoutId,
              planCode: planCode,
              cardNumber: _cardNumberController.text.trim(),
              paymentPin: _pinController.text.trim(),
              expectedTotal: widget.totalAmount,
            );
        widget.onPaymentSuccess?.call();
        final expiry = DateTime.tryParse(subscription['expiresAt']?.toString() ?? '');
        successMessage = expiry == null
            ? 'Your Premium subscription is now active.'
            : 'Your Premium subscription is active until ${expiry.toLocal().toString().split('.').first}.';
      } else {
        final cart = context.read<CartProvider>();
        final account = context.read<AccountProvider>();
        final address = _addressController.text.trim();

        if (cart.cart.isEmpty) {
          throw const RayeApiException(
            code: 'CART_EMPTY',
            message: 'Your cart is empty.',
          );
        }
        if (address.length < 8) {
          throw const RayeApiException(
            code: 'INVALID_ADDRESS',
            message: 'Enter a complete delivery address.',
          );
        }

        // The Java server reads the persistent cart, rechecks prices and stock,
        // verifies the payment PIN, then writes the order and transaction in
        // one MySQL transaction. No local stock mutation happens before it.
        final order = await context.read<OrderProvider>().checkout(
              checkoutId: _checkoutId,
              cardNumber: _cardNumberController.text.trim(),
              paymentPin: _pinController.text.trim(),
              shippingAddress: address,
              expectedTotal: cart.totalPrice +
                  _shippingFee(context.read<AuthProvider>().currentUser?.isPremium ?? false),
            );

        cart.clearCart();
        await account.addAddress(address, makeDefault: true);
        await context.read<ProductCatalogProvider>().loadCatalogue();
        successMessage =
            'Order ${order.id} has been placed successfully.\n'
            'Order total: \$${order.total.toStringAsFixed(2)}';
      }

      if (!mounted) return;
      setState(() => _isProcessing = false);
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Payment Successful'),
          content: Text(
            successMessage,
            style: const TextStyle(fontFamily: 'NotoSerif'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on RayeApiException catch (error) {
      if (error.code == 'PRICE_CHANGED' && mounted && !widget.isSubscription) {
        await context.read<CartProvider>().loadFromServer();
      }
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage = rayeErrorMessage(
          error,
          fallback: 'Payment could not be completed. Please try again.',
        );
      });
    } on RayeSocketException catch (error) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage = rayeErrorMessage(
          error,
          fallback: 'Payment could not be completed. Please try again.',
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage = 'Payment could not be completed. Please try again.';
      });
    }
  }

  bool _isValidExpiry(String value) {
    final match = RegExp(r'^(0[1-9]|1[0-2])/(\d{2})$').firstMatch(value);
    if (match == null) return false;

    final month = int.parse(match.group(1)!);
    final year = 2000 + int.parse(match.group(2)!);
    final now = DateTime.now();
    return year > now.year || (year == now.year && month >= now.month);
  }

  void _formatExpiryInput(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    final limitedDigits = digits.length > 4 ? digits.substring(0, 4) : digits;
    final formatted = limitedDigits.length <= 2
        ? limitedDigits
        : '${limitedDigits.substring(0, 2)}/${limitedDigits.substring(2)}';

    if (formatted == value) return;
    _expiryDateController.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  bool _passesLuhn(String value) {
    var sum = 0;
    final parity = value.length % 2;
    for (var index = 0; index < value.length; index++) {
      var digit = int.parse(value[index]);
      if (index % 2 == parity) {
        digit *= 2;
        if (digit > 9) digit -= 9;
      }
      sum += digit;
    }
    return sum % 10 == 0;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final account = context.watch<AccountProvider>();
    final cart = context.watch<CartProvider>();
    final isPremium = auth.currentUser?.isPremium ?? false;
    final shippingFee = _shippingFee(isPremium);
    final amount = widget.isSubscription
        ? widget.totalAmount
        : cart.totalPrice + shippingFee;

    return Scaffold(
      appBar: const BasicAppbar(
        title: Text('Checkout'),
      ),
      resizeToAvoidBottomInset: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!widget.isSubscription) ...[
                Text(
                  'Delivery Address',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (account.addresses.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    value: account.addresses.contains(_addressController.text)
                        ? _addressController.text
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Choose a saved address',
                      border: OutlineInputBorder(),
                    ),
                    items: account.addresses
                        .map(
                          (address) => DropdownMenuItem<String>(
                            value: address,
                            child: Text(
                              address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _addressController.text = value);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                TextFormField(
                  controller: _addressController,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Address',
                    hintText: 'Enter your delivery address',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Delivery address is required.';
                    }
                    if (value.trim().length < 8) {
                      return 'Please enter a more complete address.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
              ],
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF26364A), Color(0xFF101820)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'RAYE CARD',
                      style: TextStyle(
                        color: Colors.white70,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      _cardNumberController.text.isEmpty
                          ? '•••• •••• •••• ••••'
                          : _formatCardNumber(_cardNumberController.text),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _expiryDateController.text.isEmpty
                              ? 'MM/YY'
                              : _expiryDateController.text,
                          style: const TextStyle(color: Colors.white),
                        ),
                        Text(
                          'CVV: •••',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              TextFormField(
                controller: _cardNumberController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(16),
                ],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Card Number',
                  hintText: '16 digits',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null ||
                      !RegExp(r'^\d{16}$').hasMatch(value) ||
                      !_passesLuhn(value)) {
                    return 'Enter a valid 16-digit card number.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _expiryDateController,
                      keyboardType: TextInputType.datetime,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9/]'),
                        ),
                        LengthLimitingTextInputFormatter(5),
                      ],
                      onChanged: (value) {
                        _formatExpiryInput(value);
                        setState(() {});
                      },
                      decoration: const InputDecoration(
                        labelText: 'Expiry (MM/YY)',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || !_isValidExpiry(value)) {
                          return 'Enter a valid future date (MM/YY).';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _cvvController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'CVV',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null ||
                            !RegExp(r'^\d{3,4}$').hasMatch(value)) {
                          return 'Enter 3 or 4 digits';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _pinController,
                keyboardType: TextInputType.text,
                obscureText: true,
                inputFormatters: [LengthLimitingTextInputFormatter(4)],
                decoration: const InputDecoration(
                  labelText: 'Payment PIN',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().length != 4) {
                    return 'Enter your 4-character payment PIN.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              if (!widget.isSubscription) ...[
                _AmountRow(
                  label: 'Subtotal',
                  amount: cart.totalPrice,
                ),
                const SizedBox(height: 6),
                _AmountRow(
                  label: isPremium ? 'Shipping (Premium)' : 'Shipping',
                  amount: shippingFee,
                  free: isPremium,
                ),
                const Divider(height: 22),
              ],
              _AmountRow(
                label: 'Total',
                amount: amount,
                bold: true,
              ),
              const SizedBox(height: 20),
              if (!widget.isSubscription && cart.isLoading) ...[
                const LinearProgressIndicator(),
              ],
              if (!widget.isSubscription && cart.lastError != null) ...[
                Text(
                  cart.lastError!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
                const SizedBox(height: 8),
              ],
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isProcessing || (!widget.isSubscription && cart.isLoading)
                      ? null
                      : () {
                          if (_formKey.currentState?.validate() != true) {
                            setState(() {
                              _errorMessage = 'Please correct the fields above.';
                            });
                            return;
                          }
                          _completePayment();
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  child: _isProcessing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Pay Now'),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatCardNumber(String value) {
    final groups = <String>[];
    for (var start = 0; start < value.length; start += 4) {
      final end = (start + 4).clamp(0, value.length).toInt();
      groups.add(value.substring(start, end));
    }
    return groups.join(' ');
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.amount,
    this.bold = false,
    this.free = false,
  });

  final String label;
  final double amount;
  final bool bold;
  final bool free;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      fontSize: bold ? 17 : 14,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(
          free ? 'FREE' : '\$${amount.toStringAsFixed(2)}',
          style: style,
        ),
      ],
    );
  }
}
