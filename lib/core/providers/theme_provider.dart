import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';

class ThemeProvider with ChangeNotifier {
  static const String _themeKey = 'theme_mode';

  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;

  bool get isDarkMode => _themeMode == ThemeMode.dark;

  ThemeProvider() {
    _loadThemeFromPrefs();
  }

  /// Load saved theme preference ('light', 'dark', or 'system').
  Future<void> _loadThemeFromPrefs() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? themeString = prefs.getString(_themeKey);

      if (themeString != null) {
        final ThemeMode loaded = switch (themeString) {
          'dark' => ThemeMode.dark,
          'system' => ThemeMode.system,
          _ => ThemeMode.light,
        };
        if (_themeMode != loaded) {
          _themeMode = loaded;
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Error loading theme: $e');
    }
  }

  /// Save theme preference.
  Future<void> _saveThemeToPrefs() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String value = switch (_themeMode) {
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
        ThemeMode.light => 'light',
      };
      await prefs.setString(_themeKey, value);
    } catch (e) {
      debugPrint('Error saving theme: $e');
    }
  }

  /// Toggle between light and dark themes.
  Future<void> toggleTheme() async {
    _themeMode =
        _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    await _saveThemeToPrefs();
    notifyListeners();
  }

  /// Set specific theme mode (`ThemeMode.light`, `ThemeMode.dark`, or `ThemeMode.system`).
  Future<void> setTheme(ThemeMode themeMode) async {
    if (_themeMode == themeMode) return;
    _themeMode = themeMode;
    await _saveThemeToPrefs();
    notifyListeners();
  }

  /// Cached Material 3 Light Theme ("Sanaa Night Transit").
  ThemeData get lightTheme => AppTheme.light;

  /// Cached Material 3 Dark Theme ("Sanaa Night Transit").
  ThemeData get darkTheme => AppTheme.dark;
}
