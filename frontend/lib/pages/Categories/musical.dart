import 'package:flutter/material.dart';

import '../../products/musical_products_data.dart';
import 'product_category_page.dart';

class MusicalInstrumentsPage extends StatelessWidget {
  const MusicalInstrumentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ProductCategoryPage(
      title: 'Musical Instruments',
      category: 'Musical Instruments',
      products: musicalProducts,
    );
  }
}
