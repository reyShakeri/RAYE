import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../pages/Cart/cart_provider.dart';
import '../../products/product_model.dart';
import '../../products/inventory_provider.dart';
import '../../theme/sizes.dart';
import 'next_purchase_provider.dart';

class NextPurchasePage extends StatelessWidget {
  const NextPurchasePage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NextPurchaseProvider>();
    final products = provider.products;

    return Scaffold(
      appBar: AppBar(title: const Text('Save for Later')),
      body: products.isEmpty
          ? const Center(child: Text('Your saved list is empty.'))
          : ListView.separated(
              padding: const EdgeInsets.all(TSizes.md),
              itemCount: products.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final product = products[index];
                return _SavedProductTile(product: product);
              },
            ),
    );
  }
}

class _SavedProductTile extends StatelessWidget {
  const _SavedProductTile({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final availableStock = context.select<InventoryProvider, int>(
      (provider) => provider.stockFor(product.id, fallback: product.stock),
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                product.imageUrl,
                width: 68,
                height: 68,
                fit: BoxFit.cover,
                cacheWidth: 204,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  width: 68,
                  height: 68,
                  child: Icon(Icons.image_not_supported_outlined),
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
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text('\$${product.effectivePrice.toStringAsFixed(2)}'),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Move to cart',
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
                      context.read<NextPurchaseProvider>().remove(product.id);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${product.name} moved to cart.')),
                      );
                    },
              icon: const Icon(Icons.add_shopping_cart),
            ),
            IconButton(
              tooltip: 'Remove',
              onPressed: () {
                context.read<NextPurchaseProvider>().remove(product.id);
              },
              icon: const Icon(Icons.delete_outline, color: Colors.red),
            ),
          ],
        ),
      ),
    );
  }
}
