import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'pages/Auth/auth_provider.dart';
import 'pages/Cart/cart_provider.dart';
import 'pages/Cart/order_provider.dart';
import 'pages/profile/account_provider.dart';
import 'pages/profile/next_purchase_provider.dart';
import 'pages/profile/wishlist_provider.dart';
import 'products/beauty_products_data.dart';
import 'products/camping_products_data.dart';
import 'products/clothing_products_data.dart';
import 'products/electronic_products_data.dart';
import 'products/home_products_data.dart';
import 'products/inventory_provider.dart';
import 'products/product_engagement_provider.dart';
import 'products/musical_products_data.dart';
import 'products/product_model.dart';
import 'products/product_catalog_provider.dart';
import 'theme/theme_mode_provider.dart';

void main() {
  final catalogue = <Product>[
    ...beautyProducts,
    ...campingProducts,
    ...clothingProducts,
    ...electronicProducts,
    ...homeProducts,
    ...musicalProducts,
  ];

  final authProvider = AuthProvider();

  // Register shared providers above the app so every route uses the same state.
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => authProvider),
        ChangeNotifierProvider(create: (_) => ThemeModeProvider()),
        ChangeNotifierProvider(create: (_) => ProductEngagementProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider(authProvider: authProvider)),
        ChangeNotifierProvider(create: (_) => OrderProvider(authProvider: authProvider)),
        ChangeNotifierProvider(
          create: (_) => ProductCatalogProvider(fallbackProducts: catalogue),
        ),
        ChangeNotifierProvider(
          create: (context) => WishlistProvider(
            authProvider: authProvider,
            catalogProvider: context.read<ProductCatalogProvider>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => NextPurchaseProvider(
            authProvider: authProvider,
            catalogProvider: context.read<ProductCatalogProvider>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => AccountProvider(authProvider: authProvider),
        ),
        ChangeNotifierProxyProvider<ProductCatalogProvider, InventoryProvider>(
          create: (_) => InventoryProvider(products: catalogue),
          update: (_, catalog, inventory) {
            final current = inventory ?? InventoryProvider(products: catalogue);
            current.replaceProducts(catalog.products, notify: false);
            return current;
          },
        ),
      ],
      child: const App(),
    ),
  );
}
