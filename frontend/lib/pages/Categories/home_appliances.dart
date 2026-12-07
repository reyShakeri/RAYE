import 'package:flutter/material.dart';

import '../../products/home_products_data.dart';
import 'product_category_page.dart';

class HomeAppliancesPage extends StatelessWidget {
  const HomeAppliancesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ProductCategoryPage(
      title: 'Home Appliances',
      category: 'Home Appliances',
      products: homeProducts,
    );
  }
}
