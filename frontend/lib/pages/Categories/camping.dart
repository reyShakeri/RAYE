import 'package:flutter/material.dart';

import '../../products/camping_products_data.dart';
import 'product_category_page.dart';

class CampingPage extends StatelessWidget {
  const CampingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ProductCategoryPage(
      title: 'Camping & Outdoors',
      category: 'Camping & Outdoors',
      products: campingProducts,
    );
  }
}
