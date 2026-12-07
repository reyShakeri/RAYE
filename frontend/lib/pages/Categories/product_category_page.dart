import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../common/helper/search.dart';
import '../../common/widgets/appbar/app_bar.dart';
import '../../common/widgets/navigation_bar.dart';
import '../../common/widgets/product_related/product_card_vertical.dart';
import '../../common/widgets/product_related/product_det.dart';
import '../../products/product_model.dart';
import '../../products/inventory_provider.dart';
import '../../products/product_catalog_provider.dart';

class ProductCategoryPage extends StatefulWidget {
  const ProductCategoryPage({
    super.key,
    required this.title,
    required this.products,
    this.category,
  });

  final String title;
  final List<Product> products;
  final String? category;

  @override
  State<ProductCategoryPage> createState() => _ProductCategoryPageState();
}

class _ProductCategoryPageState extends State<ProductCategoryPage> {
  final TextEditingController _searchController = TextEditingController();
  String _sortCriteria = 'Default';
  List<Product> _visibleProducts = <Product>[];
  late List<Product> _sourceProducts;

  static const List<String> _sortOptions = <String>[
    'Default',
    'Best Selling',
    'Price: Low to High',
    'Price: High to Low',
    'Rating',
    'Name',
  ];

  @override
  void initState() {
    super.initState();
    _sourceProducts = List<Product>.from(widget.products);
    _applyFilters();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadRemoteProducts();
    });
  }

  Future<void> _loadRemoteProducts() async {
    final category = widget.category;
    if (category == null || category.isEmpty) return;
    final products = await context
        .read<ProductCatalogProvider>()
        .loadCategoryProducts(category);
    if (!mounted) return;
    setState(() {
      _sourceProducts = products;
      _applyFilters();
    });
  }

  void _applyFilters() {
    final query = _searchController.text.trim().toLowerCase();
    final result = _sourceProducts.where((product) {
      if (query.isEmpty) return true;
      return product.name.toLowerCase().contains(query) ||
          product.brand.toLowerCase().contains(query) ||
          product.category.toLowerCase().contains(query);
    }).toList();

    switch (_sortCriteria) {
      case 'Best Selling':
        result.sort((a, b) => b.sold.compareTo(a.sold));
        break;
      case 'Price: Low to High':
        result.sort(
          (a, b) => a.effectivePrice.compareTo(b.effectivePrice),
        );
        break;
      case 'Price: High to Low':
        result.sort(
          (a, b) => b.effectivePrice.compareTo(a.effectivePrice),
        );
        break;
      case 'Rating':
        result.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case 'Name':
        result.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        break;
    }

    _visibleProducts = result;
  }

  void _filterProducts(String _) {
    setState(_applyFilters);
  }

  void _sortProducts(String? criteria) {
    if (criteria == null) return;
    setState(() {
      _sortCriteria = criteria;
      _applyFilters();
    });
  }

  void _openProduct(Product product) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailsPage(product: product),
      ),
    );
  }

  void _onNavigationTap(int index) {
    if (index == 1) return;
    const routes = <String>[
      '/home',
      '/categories',
      '/cart',
      '/profile',
    ];
    Navigator.pushReplacementNamed(context, routes[index]);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<InventoryProvider>();
    return Scaffold(
      appBar: BasicAppbar(
        title: Row(
          children: [
            Expanded(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.notoSerif(fontSize: 17),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Sort products',
              onSelected: _sortProducts,
              icon: const Icon(Icons.sort),
              itemBuilder: (context) => _sortOptions
                  .map(
                    (option) => PopupMenuItem<String>(
                      value: option,
                      child: Text(option),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: SearchField(
              controller: _searchController,
              onChanged: _filterProducts,
            ),
          ),
          Expanded(
            child: _visibleProducts.isEmpty
                ? const Center(child: Text('No products found.'))
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
                    itemCount: _visibleProducts.length,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      mainAxisExtent: 286,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 10,
                    ),
                    itemBuilder: (context, index) {
                      final product = _visibleProducts[index];
                      return ProductCard(
                        product: product,
                        onTap: () => _openProduct(product),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: CustomBottomNavigationBar(
        currentIndex: 1,
        onTap: _onNavigationTap,
      ),
    );
  }
}
