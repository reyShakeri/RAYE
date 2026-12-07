import 'package:flutter/material.dart';

import '../../products/clothing_products_data.dart';
import 'product_category_page.dart';

class ClothingPage extends StatelessWidget {
  const ClothingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ProductCategoryPage(
      title: 'Clothing',
      category: 'Clothing',
      products: clothingProducts,
    );
  }
}
