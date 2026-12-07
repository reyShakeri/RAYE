import 'package:flutter/material.dart';

/// Session-only theme preference. Persistence can be added with app settings later.
class ThemeModeProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  void setDarkMode(bool enabled) {
    final nextMode = enabled ? ThemeMode.dark : ThemeMode.light;
    if (_themeMode == nextMode) return;
    _themeMode = nextMode;
    notifyListeners();
  }

  void useSystemTheme() {
    if (_themeMode == ThemeMode.system) return;
    _themeMode = ThemeMode.system;
    notifyListeners();
  }
}
