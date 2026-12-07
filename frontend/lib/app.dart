import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:raye/pages/Auth/signin.dart';
import 'package:raye/pages/Cart/cart.dart';
import 'package:raye/pages/Categories/categories.dart';
import 'package:raye/theme/app_theme.dart';
import 'pages/home.dart';
import 'pages/profile/profile.dart';
import 'theme/theme_mode_provider.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeModeProvider>().themeMode;
    return GetMaterialApp(
      title: 'RAYE',
      routes: {
        '/home': (context) => const HomePage(),
        '/categories': (context) => const CategoriesPage(),
        '/cart': (context) => const CartPage(),
        '/profile': (context) => const ProfilePage(),
      },
      themeMode: themeMode,
      theme: TAppTheme.lightTheme,
      darkTheme: TAppTheme.darkTheme,
      debugShowCheckedModeBanner: false,
      home: const LoginPage(),
    );
  }
}
