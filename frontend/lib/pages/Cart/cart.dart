import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../common/helper/helper_functions.dart';
import '../../common/widgets/appbar/app_bar.dart';
import '../../common/widgets/navigation_bar.dart';
import '../Auth/auth_provider.dart';
import '../../pages/profile/next_purchase_provider.dart';
import '../../theme/app_colors.dart';
import 'cart_provider.dart';
import 'checkout.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CartProvider>().loadFromServer();
    });
  }

  void _onNavigationTap(BuildContext context, int index) {
    if (index == 2) return;
    const routes = <String>[
      '/home',
      '/categories',
      '/cart',
      '/profile',
    ];
    Navigator.pushReplacementNamed(context, routes[index]);
  }

  @override
  Widget build(BuildContext context) {
    final dark = HelperFunctions.isDarkMode(context);
    final cartProvider = context.watch<CartProvider>();
    final isPremium = context.watch<AuthProvider>().currentUser?.isPremium ?? false;
    final nextPurchaseProvider = context.read<NextPurchaseProvider>();

    final shippingFee = isPremium ? 0.0 : 20.0;
    final subtotal = cartProvider.totalPrice;
    final total = subtotal + shippingFee;

    return Scaffold(
      appBar: BasicAppbar(
        title: Text('Your Cart', style: GoogleFonts.notoSerif()),
      ),
      // Keep a failed request separate from a genuinely empty cart.
      body: cartProvider.isLoading && cartProvider.cart.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : cartProvider.cart.isEmpty
              ? RefreshIndicator(
                  onRefresh: cartProvider.loadFromServer,
                  child: _EmptyCartView(
                    hasError: cartProvider.lastError != null,
                    onRetry: cartProvider.loadFromServer,
                    onExploreProducts: () =>
                        Navigator.pushReplacementNamed(context, '/home'),
                    onBrowseCategories: () =>
                        Navigator.pushReplacementNamed(context, '/categories'),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
                        itemCount: cartProvider.cart.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final product = cartProvider.cart[index];
                          return Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.asset(
                                      product.imageUrl,
                                      width: 76,
                                      height: 76,
                                      fit: BoxFit.cover,
                                      cacheWidth: 228,
                                      errorBuilder: (context, error, stackTrace) =>
                                          const SizedBox(
                                        width: 76,
                                        height: 76,
                                        child: Icon(
                                          Icons.image_not_supported_outlined,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          product.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          spacing: 6,
                                          runSpacing: 2,
                                          children: [
                                            Text(
                                              '\$${product.effectivePrice.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            if (product.hasDiscount) ...[
                                              Text(
                                                '\$${product.price.toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                  color: Colors.grey,
                                                  decoration: TextDecoration.lineThrough,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              Text(
                                                '${product.effectiveOffPercentage}% off',
                                                style: const TextStyle(
                                                  color: Colors.green,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (product.stock <= 0 || product.quantity > product.stock) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            product.stock <= 0
                                                ? 'Out of stock — remove this item to continue.'
                                                : 'Only ${product.stock} item(s) currently available.',
                                            style: const TextStyle(color: Colors.red, fontSize: 11),
                                          ),
                                        ],
                                        const SizedBox(height: 4),
                                        Wrap(
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 4,
                                          children: [
                                            IconButton(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              constraints: const BoxConstraints(
                                                minWidth: 32,
                                                minHeight: 32,
                                              ),
                                              padding: EdgeInsets.zero,
                                              onPressed: product.quantity > 1
                                                  ? () {
                                                      cartProvider.updateQuantity(
                                                        product.id,
                                                        product.quantity - 1,
                                                      );
                                                    }
                                                  : null,
                                              icon: const Icon(
                                                Icons.remove_circle_outline,
                                                size: 20,
                                              ),
                                            ),
                                            Text('${product.quantity}'),
                                            IconButton(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              constraints: const BoxConstraints(
                                                minWidth: 32,
                                                minHeight: 32,
                                              ),
                                              padding: EdgeInsets.zero,
                                              onPressed:
                                                  product.quantity < product.stock
                                                      ? () {
                                                          cartProvider.updateQuantity(
                                                            product.id,
                                                            product.quantity + 1,
                                                          );
                                                        }
                                                      : null,
                                              icon: const Icon(
                                                Icons.add_circle_outline,
                                                size: 20,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Save for later',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () async {
                                          final removed = await cartProvider.removeFromCart(product);
                                          if (!context.mounted) return;
                                          if (!removed) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  cartProvider.lastError ??
                                                      'Could not update your cart.',
                                                ),
                                              ),
                                            );
                                            return;
                                          }
                                          final added = nextPurchaseProvider.add(product);
                                          ScaffoldMessenger.of(context)
                                            ..hideCurrentSnackBar()
                                            ..showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  added
                                                      ? '${product.name} saved for later.'
                                                      : '${product.name} was already saved.',
                                                ),
                                              ),
                                            );
                                        },
                                        icon: const Icon(
                                          Icons.bookmark_add_outlined,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Remove from cart',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () {
                                          cartProvider.removeFromCart(product);
                                        },
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        decoration: BoxDecoration(
                          color: dark ? TColors.dark : TColors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 12,
                              offset: const Offset(0, -3),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (cartProvider.lastError != null) ...[
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Some cart changes could not be saved. Please try again.',
                                  style: const TextStyle(color: Colors.red, fontSize: 12),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            _SummaryRow(
                              label: 'Subtotal',
                              value: '\$${subtotal.toStringAsFixed(2)}',
                            ),
                            const SizedBox(height: 6),
                            _SummaryRow(
                              label: isPremium ? 'Shipping (Premium)' : 'Shipping Fee',
                              value: shippingFee == 0
                                  ? 'FREE'
                                  : '\$${shippingFee.toStringAsFixed(2)}',
                            ),
                            const Divider(height: 18),
                            _SummaryRow(
                              label: 'Total',
                              value: '\$${total.toStringAsFixed(2)}',
                              bold: true,
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: () {
                                  Get.to(
                                    () => CheckoutPage(totalAmount: total),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TColors.primary,
                                  foregroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                ),
                                child: const Text('Checkout'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
      bottomNavigationBar: CustomBottomNavigationBar(
        currentIndex: 2,
        onTap: (index) => _onNavigationTap(context, index),
      ),
    );
  }
}

class _EmptyCartView extends StatelessWidget {
  const _EmptyCartView({
    required this.hasError,
    required this.onRetry,
    required this.onExploreProducts,
    required this.onBrowseCategories,
  });

  final bool hasError;
  final VoidCallback onRetry;
  final VoidCallback onExploreProducts;
  final VoidCallback onBrowseCategories;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = colors.primary.withValues(alpha: dark ? 0.18 : 0.08);

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 36,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 164,
                        height: 164,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent,
                          border: Border.all(
                            color: colors.primary.withValues(alpha: 0.12),
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          hasError
                              ? Icons.cloud_off_outlined
                              : Icons.shopping_bag_outlined,
                          size: 72,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        hasError
                            ? "We couldn't load your cart"
                            : 'Your cart is empty',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.notoSerif(
                          fontSize: 23,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).textTheme.titleLarge?.color,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        hasError
                            ? 'Please try again in a moment.'
                            : 'Find something you love and it will be waiting here.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                              height: 1.5,
                            ),
                      ),
                      const SizedBox(height: 26),
                      if (hasError)
                        OutlinedButton.icon(
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Try Again'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colors.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        )
                      else ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: onExploreProducts,
                            icon: const Icon(Icons.arrow_forward),
                            label: const Text('Explore Products'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.primary,
                              foregroundColor: colors.onPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: onBrowseCategories,
                          child: const Text('Browse Categories'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      fontSize: bold ? 16 : 14,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
