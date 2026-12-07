import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import '../../theme/app_colors.dart';
import '../helper/helper_functions.dart';

class CustomBottomNavigationBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const CustomBottomNavigationBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final darkMode = HelperFunctions.isDarkMode(context);

    return NavigationBar(
      height: 80,
      elevation: 0,
      selectedIndex: currentIndex,
      onDestinationSelected: onTap,
      backgroundColor: darkMode ? TColors.dark : Colors.white,
      indicatorColor: darkMode
          ? TColors.white.withValues(alpha: 0.1)
          : TColors.dark.withValues(alpha: 0.1),
      destinations: const [
        NavigationDestination(icon: Icon(Iconsax.home), label: 'Home'),
        NavigationDestination(
          icon: Icon(Iconsax.category),
          label: 'Categories',
        ),
        NavigationDestination(icon: Icon(Iconsax.shopping_cart), label: 'Cart'),
        NavigationDestination(icon: Icon(Iconsax.user), label: 'Profile'),
      ],
    );
  }
}
