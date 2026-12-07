import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../common/helper/helper_functions.dart';
import '../../common/widgets/appbar/app_bar.dart';
import '../../common/widgets/navigation_bar.dart';
import '../../pages/Cart/cart_provider.dart';
import '../../products/product_model.dart';
import '../../products/inventory_provider.dart';
import '../../theme/sizes.dart';
import 'wishlist_provider.dart';

class WishlistPage extends StatelessWidget {
  const WishlistPage({super.key});

  @override
  Widget build(BuildContext context) {
    final wishlist = context.watch<WishlistProvider>().wishlist;

    return Scaffold(
      appBar: BasicAppbar(
        title: Text('Wishlist', style: GoogleFonts.notoSerif()),
      ),
      body: wishlist.isEmpty
          ? Center(
              child: Text(
                'Your wishlist is empty.',
                style: GoogleFonts.notoSerif(
                  fontSize: 18,
                  color: Colors.grey,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(TSizes.md),
              itemCount: wishlist.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: TSizes.spaceBtItems),
              itemBuilder: (context, index) {
                return _WishlistProductTile(product: wishlist[index]);
              },
            ),
      bottomNavigationBar: CustomBottomNavigationBar(
        currentIndex: 3,
        onTap: (index) {
          if (index == 3) return;
          const routes = <String>[
            '/home',
            '/categories',
            '/cart',
            '/profile',
          ];
          Navigator.pushReplacementNamed(context, routes[index]);
        },
      ),
    );
  }
}

class _WishlistProductTile extends StatelessWidget {
  const _WishlistProductTile({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final dark = HelperFunctions.isDarkMode(context);
    final availableStock = context.select<InventoryProvider, int>(
      (provider) => provider.stockFor(product.id, fallback: product.stock),
    );

    return Card(
      margin: EdgeInsets.zero,
      elevation: TSizes.cardElevation,
      color: dark ? const Color(0xFF222222) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(TSizes.md),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(TSizes.productImageRadius),
              child: Image.asset(
                product.imageUrl,
                width: TSizes.imageThumbSize,
                height: TSizes.imageThumbSize,
                fit: BoxFit.cover,
                cacheWidth: 240,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  width: TSizes.imageThumbSize,
                  height: TSizes.imageThumbSize,
                  child: Icon(Icons.image_not_supported_outlined),
                ),
              ),
            ),
            const SizedBox(width: TSizes.spaceBtItems),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.notoSerif(
                      fontSize: TSizes.fontSizeMd,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '\$${product.effectivePrice.toStringAsFixed(2)}',
                    style: GoogleFonts.notoSerif(
                      fontSize: TSizes.fontSizeSm,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: availableStock <= 0
                        ? null
                        : () async {
                            final cart = context.read<CartProvider>();
                            final added = await cart.addToCart(
                              product,
                              availableStock: availableStock,
                            );
                            if (!context.mounted || !added) {
                              if (context.mounted && cart.lastError != null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(cart.lastError!)),
                                );
                              }
                              return;
                            }
                            context.read<WishlistProvider>().removeById(product.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('${product.name} added to cart.')),
                            );
                          },
                    icon: const Icon(Icons.add_shopping_cart, size: 18),
                    label: const Text('Add to Cart'),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Remove from wishlist',
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () {
                context.read<WishlistProvider>().removeById(product.id);
              },
            ),
          ],
        ),
      ),
    );
  }
}
