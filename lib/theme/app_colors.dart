import 'package:flutter/material.dart';

class AppColors {
  static const primary = Color(0xFF174C3C);
  static const secondary = Color(0xFF35A779);
  static const accent = Color(0xFFF4A261);
  static const black = Color(0xFF202923);
  static const white = Color(0xFFFFFFFF);
  static const grey = Color(0xFF5F6C64);
  static const lightGrey = Color(0xFFE5EBE6);
  static const backgroundGrey = Color(0xFFF8F9F7);
  static const headerBlue = primary;
  static const textDark = black;
  static const textMuted = grey;
  static const positive = Color(0xFF22704F);
  static const neutral = Color(0xFF8C5715);
  static const negative = Color(0xFFA63E41);

  static ThemeData theme() {
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: lightGrey),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        surface: white,
        error: negative,
      ),
      scaffoldBackgroundColor: backgroundGrey,
      appBarTheme: const AppBarTheme(backgroundColor: backgroundGrey),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
            fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1.3),
        headlineSmall:
            TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.5),
        titleLarge: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.4),
        titleMedium: TextStyle(fontWeight: FontWeight.w700),
      ).apply(bodyColor: black, displayColor: black),
      cardTheme: CardThemeData(
        color: white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: lightGrey),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: white,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: primary, width: 2)),
        hintStyle: const TextStyle(color: grey),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48), shape: shape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48), shape: shape),
      ),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}
