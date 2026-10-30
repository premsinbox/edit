import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
      primaryContainer: dark ? const Color(0xff164b3e) : highlight,
      onPrimaryContainer: dark ? highlight : const Color(0xff005440),
      secondary: green,
      error: dark ? const Color(0xffffb4ab) : const Color(0xffba1a1a),
      surface: dark ? const Color(0xff172329) : Colors.white,
      onSurface: dark ? const Color(0xffe9edef) : ink,
      onSurfaceVariant: dark ? const Color(0xffa8b6bc) : muted,
      surfaceContainerLowest: dark ? const Color(0xff111b21) : Colors.white,
      surfaceContainerLow:
          dark ? const Color(0xff1b282e) : const Color(0xfff5f7f6),
      surfaceContainer:
          dark ? const Color(0xff202c33) : const Color(0xfff0f3f2),
      surfaceContainerHigh:
          dark ? const Color(0xff26353d) : const Color(0xffeaf0ed),
      surfaceContainerHighest:
          dark ? const Color(0xff304149) : const Color(0xffe4ebe7),
      outlineVariant: dark ? const Color(0xff34454d) : const Color(0xffdfe7e2),
      outline: dark ? const Color(0xff81959f) : const Color(0xff7e9288),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      colorScheme: colors,
      scaffoldBackgroundColor: dark ? ink : Colors.white,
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
      appBarTheme: const AppBarTheme(
        backgroundColor: teal,
        foregroundColor: Colors.white,
        toolbarHeight: 48,
        systemOverlayStyle: SystemUiOverlayStyle.light,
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
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
