import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../common/helper/search.dart';
import '../common/widgets/appbar/app_bar.dart';
import '../common/widgets/navigation_bar.dart';
import '../common/widgets/product_related/product_card_vertical.dart';
import '../common/widgets/product_related/product_det.dart';
import '../products/beauty_products_data.dart';
import '../products/camping_products_data.dart';
import '../products/clothing_products_data.dart';
import '../products/electronic_products_data.dart';
import '../products/home_products_data.dart';
import '../products/musical_products_data.dart';
import '../products/product_model.dart';
import '../products/product_engagement_provider.dart';
import '../pages/Auth/auth_provider.dart';
import '../products/inventory_provider.dart';
import '../products/product_catalog_provider.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  final TextEditingController _searchController = TextEditingController();
  List<Product> _filteredProducts = <Product>[];
  Timer? _searchDebounce;
  Timer? _restockPollTimer;
  Timer? _catalogueRefreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _refreshHome();
      _restockPollTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) {
          if (mounted) _checkRestockNotifications();
        },
      );
      // Refresh the catalogue periodically so changes made by the admin in
      // MySQL appear on Home without requiring the user to reopen the app.
      _catalogueRefreshTimer = Timer.periodic(
        const Duration(seconds: 60),
        (_) {
          if (mounted) {
            context.read<ProductCatalogProvider>().loadCatalogue();
          }
        },
      );
    });
  }

  List<Product> get _allProducts => <Product>[
        ...beautyProducts,
        ...campingProducts,
        ...clothingProducts,
        ...electronicProducts,
        ...homeProducts,
        ...musicalProducts,
      ];

  void _filterProducts(String query) {
    final normalizedQuery = query.trim();
    _searchDebounce?.cancel();
    if (normalizedQuery.isEmpty) {
      setState(() => _filteredProducts = <Product>[]);
      return;
    }

    final localQuery = normalizedQuery.toLowerCase();
    setState(() {
      _filteredProducts = _allProducts.where((product) {
        return product.name.toLowerCase().contains(localQuery) ||
            product.brand.toLowerCase().contains(localQuery) ||
            product.category.toLowerCase().contains(localQuery);
      }).toList();
    });

    _searchDebounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return;
      final results = await context
          .read<ProductCatalogProvider>()
          .searchProducts(normalizedQuery);
      if (!mounted || _searchController.text.trim() != normalizedQuery) return;
      setState(() => _filteredProducts = results);
    });
  }

  void _onTap(int index) {
    if (index == _currentIndex) return;

    const routes = <String>[
      '/home',
      '/categories',
      '/cart',
      '/profile',
    ];
    Navigator.pushReplacementNamed(context, routes[index]);
  }

  Future<void> _openProduct(Product product) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailsPage(product: product),
      ),
    );
    // Product details performs a fresh server read. Reload the Home sections
    // after returning so externally edited MySQL prices and stock are reflected.
    if (mounted) await _refreshHome();
  }

  Future<void> _refreshHome() async {
    await context.read<ProductCatalogProvider>().loadCatalogue();
    await _checkRestockNotifications();
  }

  Future<void> _checkRestockNotifications() async {
    final token = context.read<AuthProvider>().sessionToken;
    if (token == null) return;
    try {
      final notifications = await context
          .read<ProductEngagementProvider>()
          .checkRestockNotifications(token: token);
      if (!mounted || notifications.isEmpty) return;
      final names = notifications
          .map((item) => item['productName']?.toString() ?? 'A product')
          .toList();
      final message = names.length == 1
          ? '${names.first} is back in stock!'
          : '${names.join(', ')} are back in stock!';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      // A temporary socket outage should not block Home from being displayed.
    }
  }

  Widget _buildProductSection(
    String title,
    List<Product> products, {
    bool showSoldCount = false,
  }) {
    if (products.isEmpty) return const SizedBox.shrink();

    final cardWidth = (MediaQuery.sizeOf(context).width * 0.52)
        .clamp(168.0, 210.0)
        .toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.notoSerif(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 286,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final product = products[index];
              return SizedBox(
                width: cardWidth,
                child: ProductCard(
                  product: product,
                  showSoldCount: showSoldCount,
                  onTap: () => _openProduct(product),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _restockPollTimer?.cancel();
    _catalogueRefreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<InventoryProvider>();
    final catalogue = context.watch<ProductCatalogProvider>();
    final allProducts = catalogue.products;
    final topSellingProducts = catalogue.topSellingProducts;
    final popularProducts = allProducts.toList()
      ..sort((a, b) => b.rating.compareTo(a.rating));
    final deals = catalogue.dealProducts;

    final isSearching = _searchController.text.trim().isNotEmpty;

    return Scaffold(
      appBar: BasicAppbar(
        hideBack: true,
        title: Text(
          'RAYE',
          style: GoogleFonts.notoSerif(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshHome,
        child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SearchField(
              onChanged: _filterProducts,
              controller: _searchController,
            ),
            if (catalogue.isLoading)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            if (!catalogue.hasRemoteCatalogue && catalogue.lastError != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.orange.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_off, color: Colors.deepOrange),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Could not refresh the latest products.',
                      ),
                    ),
                    TextButton(
                      onPressed: _refreshHome,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            if (isSearching) ...[
              Text(
                'Search Results (${_filteredProducts.length})',
                style: GoogleFonts.notoSerif(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              if (_filteredProducts.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Text('No products found.'),
                  ),
                )
              else
                SizedBox(
                  height: 286,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filteredProducts.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final product = _filteredProducts[index];
                      return SizedBox(
                        width: (MediaQuery.sizeOf(context).width * 0.52)
                            .clamp(168.0, 210.0)
                            .toDouble(),
                        child: ProductCard(
                          product: product,
                          onTap: () => _openProduct(product),
                        ),
                      );
                    },
                  ),
                ),
            ] else ...[
              _buildProductSection(
                'Top Selling Products',
                topSellingProducts.take(8).toList(),
                showSoldCount: true,
              ),
              _buildProductSection(
                'Popular Products',
                popularProducts.take(8).toList(),
              ),
              _buildProductSection(
                'Deals & Offers',
                deals,
              ),
            ],
          ],
        ),
        ),
      ),
      bottomNavigationBar: CustomBottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onTap,
      ),
    );
  }
}
