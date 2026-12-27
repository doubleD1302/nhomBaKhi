import 'package:flutter/material.dart';

class AppTheme {
  static const brand = Color(0xFF1949D6);
  static const navy = Color(0xFF102756);
  static const sun = Color(0xFFFFCA47);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final canvas = dark ? const Color(0xFF0D1626) : const Color(0xFFF5F7FA);
    final surface = dark ? const Color(0xFF162237) : Colors.white;
    final ink = dark ? const Color(0xFFF1F6FF) : const Color(0xFF101D33);
    final muted = dark ? const Color(0xFFB2C2DA) : const Color(0xFF54657B);
    final line = dark ? const Color(0xFF30415C) : const Color(0xFFDDE4ED);
    final primary = dark ? const Color(0xFFA7C4FF) : brand;
    final tint = dark ? const Color(0xFF1D386B) : const Color(0xFFE6EEFF);
    final scheme =
        ColorScheme.fromSeed(seedColor: brand, brightness: brightness).copyWith(
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      primary: primary,
      onPrimary: dark ? const Color(0xFF07255B) : Colors.white,
      primaryContainer: tint,
      onPrimaryContainer: primary,
      secondaryContainer: tint,
      onSecondaryContainer: primary,
      surfaceContainerLow: canvas,
      surfaceContainerHighest: line,
      outlineVariant: line,
      outline: muted,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final text = base.textTheme.apply(bodyColor: ink, displayColor: ink);
    final button =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    final card =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    const label = TextStyle(fontWeight: FontWeight.w700, fontSize: 15);
    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      textTheme: text.copyWith(
        titleLarge: text.titleLarge?.copyWith(
            fontWeight: FontWeight.w800, fontSize: 23, letterSpacing: -0.65),
        titleMedium: text.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 17,
            height: 1.3,
            letterSpacing: -0.25),
        bodySmall:
            text.bodySmall?.copyWith(color: muted, fontSize: 13, height: 1.45),
      ),
      appBarTheme: AppBarThemeData(
        centerTitle: false,
        titleSpacing: 6,
        backgroundColor: canvas,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
            color: ink,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        elevation: 0,
        shape: card.copyWith(side: BorderSide(color: line)),
      ),
      dialogTheme: DialogThemeData(backgroundColor: surface, shape: card),
      bottomSheetTheme:
          BottomSheetThemeData(backgroundColor: surface, showDragHandle: true),
      popupMenuTheme: PopupMenuThemeData(color: surface, shape: button),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size(0, 50), shape: button, textStyle: label),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 50),
            shape: button,
            side: BorderSide(color: line),
            textStyle: label),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surface,
        prefixIconColor: muted,
        suffixIconColor: muted,
        labelStyle: TextStyle(color: muted, fontSize: 15),
        hintStyle: TextStyle(color: muted, fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: field(line),
        enabledBorder: field(line),
        focusedBorder: field(primary, 1.8),
        errorBorder: field(scheme.error),
        focusedErrorBorder: field(scheme.error, 1.8),
        errorMaxLines: 3,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primary,
        side: WidgetStateBorderSide.resolveWith((states) => BorderSide(
            color: states.contains(WidgetState.selected) ? primary : line)),
        showCheckmark: false,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle:
            TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: muted),
        secondaryLabelStyle: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600, color: scheme.onPrimary),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        surfaceTintColor: Colors.transparent,
        backgroundColor: surface,
        indicatorColor: Colors.transparent,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? primary : muted,
            size: 24)),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.selected) ? primary : muted)),
      ),
      navigationDrawerTheme: NavigationDrawerThemeData(
          backgroundColor: surface, indicatorColor: tint),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: button,
        backgroundColor: scheme.inverseSurface,
        actionTextColor: scheme.inversePrimary,
      ),
      dividerTheme: DividerThemeData(color: line, thickness: 1),
    );
  }
}
