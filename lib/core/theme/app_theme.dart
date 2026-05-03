import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData dark() {
    const primary = Color(0xFFFFB74D);
    const background = Color(0xFF1A1A1A);

    return ThemeData(
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        secondary: Color(0xFFFF9800),
        surface: Color(0xFF262626),
      ),
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF212121)),
      cardTheme: CardThemeData(
        color: const Color(0xFF2A2A2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      useMaterial3: true,
    );
  }
}
