import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../common/widgets/appbar/app_bar.dart';
import '../../common/widgets/navigation_bar.dart';
import '../home.dart';
import 'beauty_personal.dart';
import 'camping.dart';
import 'clothing.dart';
import 'electronic.dart';
import 'home_appliances.dart';
import 'musical.dart';

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  void _openCategory(BuildContext context, Widget page) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = <_CategoryItem>[
      _CategoryItem(
        title: 'Clothing',
        image: 'assets/images/categories/clothing/Clothing-category.jpg',
        page: const ClothingPage(),
      ),
      _CategoryItem(
        title: 'Home Appliances',
        image: 'assets/images/categories/homeappliances/home.jpg',
        page: const HomeAppliancesPage(),
      ),
      _CategoryItem(
        title: 'Beauty & Personal Care',
        image: 'assets/images/categories/beauty/beauty and personal care.jpg',
        page: const BeautyPage(),
      ),
      _CategoryItem(
        title: 'Electronics',
        image: 'assets/images/categories/electronics/Electronic.jpg',
        page: const ElectronicsPage(),
      ),
      _CategoryItem(
        title: 'Musical Instruments',
        image: 'assets/images/categories/musical/musical instrumets.jpg',
        page: const MusicalInstrumentsPage(),
      ),
      _CategoryItem(
        title: 'Camping & Outdoors',
        image: 'assets/images/categories/camping/camping3.jpg',
        page: const CampingPage(),
      ),
    ];

    return Scaffold(
      appBar: BasicAppbar(
        title: Text(
          'Categories',
          style: GoogleFonts.notoSerif(fontSize: 20),
        ),
        custom: const HomePage(),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: categories.length,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 240,
          mainAxisExtent: 190,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemBuilder: (context, index) {
          final category = categories[index];
          return _CategoryTile(
            category: category,
            onTap: () => _openCategory(context, category.page),
          );
        },
      ),
      bottomNavigationBar: CustomBottomNavigationBar(
        currentIndex: 1,
        onTap: (index) {
          if (index == 1) return;
          const routes = <String>[
            '/home',
            '/categories',
            '/cart',
            '/profile',
          ];
          Navigator.pushReplacementNamed(context, routes[index]);
        },
      ),
    );
  }
}

class _CategoryItem {
  const _CategoryItem({
    required this.title,
    required this.image,
    required this.page,
  });

  final String title;
  final String image;
  final Widget page;
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.onTap,
  });

  final _CategoryItem category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Image.asset(
                category.image,
                fit: BoxFit.cover,
                cacheWidth: 480,
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Icon(Icons.image_not_supported_outlined, size: 36),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 10,
              ),
              child: Text(
                category.title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
