import 'package:flutter/material.dart';

class AppTheme {
  static const green = Color(0xff25d366),
      teal = Color(0xff008069),
      highlight = Color(0xffd9fdd3),
      ink = Color(0xff111b21),
      muted = Color(0xff667781),
      surface = Color(0xfff0f2f5),
      divider = Color(0xffe9edef),
      canvas = Color(0xffefeae2);
  static ThemeData build(bool dark) {
    final colors = ColorScheme.fromSeed(
      seedColor: teal,
      brightness: dark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: dark ? const Color(0xff00a884) : teal,
      secondary: green,
      error: const Color(0xffba1a1a),
      surface: dark ? const Color(0xff202c33) : Colors.white,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      colorScheme: colors,
      scaffoldBackgroundColor: dark ? ink : Colors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: teal,
        foregroundColor: Colors.white,
        toolbarHeight: 56,
        elevation: 0,
        centerTitle: false,
      ),
      dividerTheme: const DividerThemeData(color: divider, thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xff202c33) : surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: green,
          foregroundColor: ink,
          shape: shape,
          minimumSize: const Size(48, 48),
        ),
      ),
      cardTheme: CardThemeData(elevation: 0, shape: shape),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: green,
        foregroundColor: ink,
        shape: CircleBorder(),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        selectedColor: highlight,
      ),
    );
  }
}
