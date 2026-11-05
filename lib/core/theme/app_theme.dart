import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppTheme {
  // WhatsApp Official Color Palette
  static const green = Color(0xff25d366), // WhatsApp Vibrant Accent Green
      teal = Color(0xff008069), // WhatsApp Primary Teal Green (Light)
      tealDark = Color(0xff00a884), // WhatsApp Dark Mode Accent Green
      tealDeep = Color(0xff075e54), // WhatsApp Deep Teal
      highlight = Color(0xffdcf8c6), // WhatsApp Chat Bubble Light Green
      ink = Color(0xff0b141a), // WhatsApp Dark Background
      darkSurface = Color(0xff111b21), // WhatsApp Dark Surface
      darkCard = Color(0xff1f2c34), // WhatsApp Dark Card Surface
      darkContainer = Color(0xff2a3942), // WhatsApp Dark Container
      muted = Color(0xff667781), // WhatsApp Light Muted Secondary Text
      mutedDark = Color(0xff8696a0), // WhatsApp Dark Muted Secondary Text
      surface = Color(0xfff0f2f5), // WhatsApp Light Scaffold Background
      divider = Color(0xffe9edef), // WhatsApp Light Divider
      dividerDark = Color(0xff222e35), // WhatsApp Dark Divider
      canvas = Color(0xffece5dd); // WhatsApp Chat Doodle / Canvas Background

  static ThemeData build(bool dark) {
    final colors = ColorScheme.fromSeed(
      seedColor: dark ? tealDark : teal,
      brightness: dark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: dark ? tealDark : teal,
      primaryContainer: dark ? const Color(0xff005c4b) : highlight,
      onPrimaryContainer: dark ? const Color(0xffd9fdd3) : tealDeep,
      secondary: green,
      onSecondary: Colors.white,
      error: dark ? const Color(0xfff15c6d) : const Color(0xffea0038),
      surface: dark ? darkSurface : Colors.white,
      onSurface: dark ? const Color(0xffe9edef) : const Color(0xff111b21),
      onSurfaceVariant: dark ? mutedDark : muted,
      surfaceContainerLowest: dark ? ink : Colors.white,
      surfaceContainerLow:
          dark ? const Color(0xff182229) : const Color(0xfff7f8fa),
      surfaceContainer:
          dark ? darkCard : const Color(0xfff0f2f5),
      surfaceContainerHigh:
          dark ? const Color(0xff26353d) : const Color(0xffe9edef),
      surfaceContainerHighest:
          dark ? darkContainer : const Color(0xffdfe5e7),
      outlineVariant: dark ? dividerDark : divider,
      outline: dark ? mutedDark : const Color(0xff8696a0),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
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
        color: dark ? darkCard : colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
        elevation: 3,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? darkSurface : colors.surface,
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
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: dark ? tealDark : teal,
          foregroundColor: Colors.white,
          shape: shape,
          minimumSize: const Size(48, 48),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: dark ? darkCard : colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 2,
        highlightElevation: 4,
        backgroundColor: green,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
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
