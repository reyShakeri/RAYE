import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../../common/helper/helper_functions.dart';
import '../../../pages/Cart/cart_provider.dart';
import '../../../pages/profile/wishlist_provider.dart';
import '../../../products/product_model.dart';
import '../../../products/inventory_provider.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/shadows.dart';
import '../../../theme/sizes.dart';
import '../t_rounded_container.dart';
import 't_rounded_image.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    this.onTap,
    this.showSoldCount = false,
  });

  final Product product;
  final VoidCallback? onTap;
  final bool showSoldCount;

  @override
  Widget build(BuildContext context) {
    final dark = HelperFunctions.isDarkMode(context);
    final availableStock = context.select<InventoryProvider, int>(
      (provider) => provider.stockFor(product.id, fallback: product.stock),
    );
    final displayRating = context.select<InventoryProvider, double>(
      (provider) => provider.ratingFor(product.id, fallback: product.rating),
    );
    final isFavorite = context.select<WishlistProvider, bool>(
      (provider) => provider.containsProduct(product.id),
    );

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          boxShadow: [TShadowStyle.verticalProductShadow],
          borderRadius: BorderRadius.circular(TSizes.productImageRadius),
          color: dark ? TColors.darkerGrey : Colors.white,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 148,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TRoundedImage(
                    fit: BoxFit.cover,
                    imageUrl: product.imageUrl,
                    backgroundColor: dark ? TColors.dark : TColors.light,
                    applyImageRadius: false,
                    borderRadius: TSizes.productImageRadius,
                  ),
                  if (product.hasDiscount)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: TRoundedContainer(
                        radius: TSizes.sm,
                        backgroundColor: Colors.yellow.withValues(alpha: 0.9),
                        padding: const EdgeInsets.symmetric(
                          horizontal: TSizes.sm,
                          vertical: TSizes.xs,
                        ),
                        child: Text(
                          '${product.effectiveOffPercentage}% OFF',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(color: Colors.black),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Material(
                      color: dark
                          ? Colors.black.withValues(alpha: 0.75)
                          : Colors.white.withValues(alpha: 0.9),
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: isFavorite
                            ? 'Remove from wishlist'
                            : 'Add to wishlist',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          isFavorite ? Icons.favorite : Icons.favorite_border,
                          color: Colors.red,
                          size: 20,
                        ),
                        onPressed: () {
                          final wishlist = context.read<WishlistProvider>();
                          if (isFavorite) {
                            wishlist.removeById(product.id);
                          } else {
                            wishlist.addToWishlist(product);
                          }
                        },
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star,
                              size: 14,
                              color: Colors.amber,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              displayRating.toStringAsFixed(1),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 7, 8, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.brand,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Icon(
                          Iconsax.verify,
                          color: TColors.primary,
                          size: 13,
                        ),
                      ],
                    ),
                    if (showSoldCount) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Sold: ${product.sold}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Colors.grey,
                            ),
                      ),
                    ],
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '\$${product.effectivePrice.toStringAsFixed(2)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              if (product.hasDiscount)
                                Text(
                                  '\$${product.price.toStringAsFixed(2)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        decoration:
                                            TextDecoration.lineThrough,
                                        color: Colors.grey,
                                      ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        SizedBox(
                          width: 36,
                          height: 36,
                          child: IconButton(
                            tooltip: availableStock > 0
                                ? 'Add to cart'
                                : 'Out of stock',
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            style: IconButton.styleFrom(
                              backgroundColor: TColors.dark,
                              foregroundColor: TColors.light,
                              disabledBackgroundColor: Colors.grey,
                            ),
                            onPressed: availableStock > 0
                                ? () async {
                                    final cart = context.read<CartProvider>();
                                    final added = await cart.addToCart(
                                      product,
                                      availableStock: availableStock,
                                    );
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            added
                                                ? '${product.name} added to cart.'
                                                : cart.lastError ?? 'Could not add this product to the cart.',
                                          ),
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                  }
                                : null,
                            icon: const Icon(Iconsax.add_copy, size: 19),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
