import 'package:flutter/material.dart';

import '../../products/beauty_products_data.dart';
import 'product_category_page.dart';

class BeautyPage extends StatelessWidget {
  const BeautyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ProductCategoryPage(
      title: 'Beauty & Personal Care',
      category: 'Beauty & Personal Care',
      products: beautyProducts,
    );
  }
}
