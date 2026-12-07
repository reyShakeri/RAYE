import 'package:flutter/material.dart';

import '../../products/electronic_products_data.dart';
import 'product_category_page.dart';

class ElectronicsPage extends StatelessWidget {
  const ElectronicsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ProductCategoryPage(
      title: 'Electronics',
      category: 'Electronics',
      products: electronicProducts,
    );
  }
}
