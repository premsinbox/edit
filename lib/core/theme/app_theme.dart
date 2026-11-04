import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppTheme {
  static const green = Color(0xff3fcbd0),
      teal = Color(0xff007d85),
      highlight = Color(0xffd8f5f5),
      ink = Color(0xff102125),
      muted = Color(0xff60787d),
      surface = Color(0xfff1f6f7),
      divider = Color(0xffe3edef),
      canvas = Color(0xffe9f2f3);
  static ThemeData build(bool dark) {
    final colors = ColorScheme.fromSeed(
      seedColor: teal,
      brightness: dark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: dark ? const Color(0xff66dce0) : teal,
      primaryContainer: dark ? const Color(0xff173e43) : highlight,
      onPrimaryContainer: dark ? highlight : const Color(0xff124b52),
      secondary: green,
      error: dark ? const Color(0xffffb4ab) : const Color(0xffba1a1a),
      surface: dark ? const Color(0xff172a30) : Colors.white,
      onSurface: dark ? const Color(0xffe3edef) : ink,
      onSurfaceVariant: dark ? const Color(0xffa9c1c6) : muted,
      surfaceContainerLowest: dark ? const Color(0xff102125) : Colors.white,
      surfaceContainerLow:
          dark ? const Color(0xff1c3036) : const Color(0xfff5f9f9),
      surfaceContainer:
          dark ? const Color(0xff22383e) : const Color(0xffedf5f5),
      surfaceContainerHigh:
          dark ? const Color(0xff2a4148) : const Color(0xffe8f2f3),
      surfaceContainerHighest:
          dark ? const Color(0xff304b53) : const Color(0xffe0edef),
      outlineVariant: dark ? const Color(0xff37515a) : const Color(0xffd6e6e8),
      outline: dark ? const Color(0xff8aa7b0) : const Color(0xff718c92),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      colorScheme: colors,
      scaffoldBackgroundColor: dark ? ink : surface,
      textTheme: TextTheme(
        headlineSmall: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: colors.onSurface,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
        titleSmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          height: 1.4,
          color: colors.onSurface,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          height: 1.4,
          color: colors.onSurface,
        ),
        bodySmall: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
        labelLarge: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: shape,
          minimumSize: const Size(48, 48),
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: shape,
          minimumSize: const Size(48, 48),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        iconColor: colors.onSurfaceVariant,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
        elevation: 3,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? ink : surface,
        foregroundColor: colors.onSurface,
        toolbarHeight: 56,
        systemOverlayStyle:
            dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        elevation: 0,
        centerTitle: false,
      ),
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: .7,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: colors.primary, width: 1.2),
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
      cardTheme: CardThemeData(
        elevation: 0,
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        elevation: 0,
        highlightElevation: 0,
        backgroundColor: green,
        foregroundColor: ink,
        shape: CircleBorder(),
      ),
      chipTheme: ChipThemeData(
        showCheckmark: false,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        side: BorderSide(color: colors.outlineVariant),
        backgroundColor: colors.surfaceContainerLow,
        selectedColor: colors.primaryContainer,
        labelStyle: TextStyle(
          fontFamily: 'Inter',
          color: colors.onSurface,
          fontSize: 12,
        ),
      ),
    );
  }
}
